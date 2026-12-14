// 文件路径：entry/src/main/ets/common/FormPushUtil.ets
// 桌面卡片的唯一数据出口：主页面打卡、应用启动、系统定时刷新、卡片内打卡都走这里，
// 保证卡片拿到的是实时查询结果，而不是会过期的旧快照。
import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { MedicineRepository, TodayMedItem } from '../data/MedicineRepository';
import { AppDate, DoseSlots } from './AppUtils';

const CARD_TAG = 'CardDiag';

// 卡片已被移除时系统返回此错误码，需把它的 formId 从登记表清理掉。
const FORM_ID_INVALID = 16501001;

// 卡片每项的数据载荷：带打卡所需的原始 ID/时段，以及完成状态
interface CardMedPayload {
  name: string;
  time: string;
  medicineId: number;
  slots: string;
  done: boolean;
}

export class FormPushUtil {
  /**
   * 查询实时用药数据并推送到活跃卡片。
   * @param context 应用上下文，UIAbilityContext / FormExtensionContext 均可
   * @param onlyFormId 仅推送指定卡片（定时刷新时用），留空则推送全部
   */
  static async pushToday(context: common.Context, onlyFormId: string = ''): Promise<void> {
    const cardData: Record<string, string> = await FormPushUtil.buildCardData(context);

    try {
      // formId 登记表走数据库（跨进程共享）：卡片进程登记、主进程读取都能看到同一份数据。
      const allIds: string[] = await MedicineRepository.listCardForms(context);
      const formIds: string[] = onlyFormId.length > 0
        ? allIds.filter((id: string) => id === onlyFormId)
        : allIds;

      for (const id of formIds) {
        try {
          await formProvider.updateForm(id, formBindingData.createFormBindingData(cardData));
        } catch (err) {
          const e = err as BusinessError;
          if (e.code === FORM_ID_INVALID) {
            await FormPushUtil.removeFormId(context, id);
          } else {
            console.error('>>> 【卡片更新失败】formId:', id, '错误码:', e.code);
          }
        }
      }
    } catch (e) {
      console.error('>>> 【卡片推送异常】:', JSON.stringify(e));
    }
  }

  /**
   * 处理卡片上「打卡」按钮发出的 message 事件。
   * message 是 postCardAction 的 params 序列化后的字符串，形如
   * {"medicineId":3,"slots":"早餐后","taken":true}；每个时段单独打卡，兼容外层带 params 的封装。
   */
  static async handleCardCheck(context: common.Context, message: string): Promise<void> {
    try {
      hilog.info(0x0000, CARD_TAG, 'handleCardCheck msg=%{public}s', message);
      const parsed = JSON.parse(message) as Record<string, Object>;
      const payload: Record<string, Object> = (parsed['params'] as Record<string, Object>) ?? parsed;
      const medicineId = Number(payload['medicineId']);
      const slotsRaw = String(payload['slots'] ?? '');
      // taken 缺省为 true（兼容旧版只发打卡、不带该字段的消息）
      const rawTaken = payload['taken'];
      const taken: boolean = rawTaken === undefined ? true : (rawTaken === true || rawTaken === 'true');
      if (!Number.isInteger(medicineId) || medicineId <= 0 || slotsRaw.length === 0) {
        console.error('>>> 【卡片打卡参数无效】: message =', message);
        return;
      }
      hilog.info(0x0000, CARD_TAG, '打卡解析 mid=%{public}d slots=%{public}s taken=%{public}s',
        medicineId, slotsRaw, taken ? 'true' : 'false');
      const day: string = AppDate.currentDay();
      const slots: string[] = slotsRaw.split(',').filter((s: string) => s.length > 0);
      for (const slot of slots) {
        await MedicineRepository.setDoseTaken(context, medicineId, day, slot, taken);
      }
      // 打卡/撤销后立即回刷全部卡片，保证多张卡片状态一致。
      await FormPushUtil.pushToday(context, '');
    } catch (e) {
      console.error('>>> 【卡片打卡失败】:', JSON.stringify(e));
    }
  }

  /** 从登记表移除失效的 formId，避免后续推送反复踩错误。 */
  static async removeFormId(context: common.Context, formId: string): Promise<void> {
    await MedicineRepository.removeCardForm(context, formId);
  }

  /** 登记新卡片；重复添加时 ON_CONFLICT_REPLACE 保证不产生重复 ID。 */
  static async addFormId(context: common.Context, formId: string): Promise<void> {
    await MedicineRepository.addCardForm(context, formId);
  }

  /** 从数据库实时组装卡片数据，同时作为离线快照落地。 */
  private static async buildCardData(context: common.Context): Promise<Record<string, string>> {
    try {
      const all: TodayMedItem[] = await MedicineRepository.getTodayMedications(context);
      // 全部时段都推给卡片（页数稳定），每个时段一行，卡片按 done 区分完成/待服
      const cardItems: CardMedPayload[] = all.map((item: TodayMedItem): CardMedPayload => ({
        name: item.name,
        time: item.time,
        medicineId: item.medicineId,
        slots: item.slots,
        done: item.done
      }));
      // 卡片按服药时间从早到晚展示；同一时段再按药名排序，保证顺序稳定不乱跳。
      // minuteTotal 同时兼容预设时段（早餐后等）与自定义时间（HH:mm）。
      cardItems.sort((a: CardMedPayload, b: CardMedPayload): number => {
        const byTime: number = DoseSlots.minuteTotal(a.time) - DoseSlots.minuteTotal(b.time);
        if (byTime !== 0) {
          return byTime;
        }
        if (a.name < b.name) {
          return -1;
        }
        return a.name > b.name ? 1 : 0;
      });
      hilog.info(0x0000, CARD_TAG, 'buildCardData total=%{public}d payload=%{public}s',
        all.length, JSON.stringify(cardItems));

      // 待服统计与下一剂只算未完成的药品
      const pending: TodayMedItem[] = all.filter((item: TodayMedItem): boolean => !item.done);
      let nextTime: string = '';
      if (pending.length > 0) {
        let earliest = pending[0];
        for (const item of pending) {
          if (DoseSlots.minuteTotal(item.time) < DoseSlots.minuteTotal(earliest.time)) {
            earliest = item;
          }
        }
        nextTime = `下一剂 ${DoseSlots.timeOf(earliest.time)} · ${earliest.name}`;
      }
      let countText: string = '今日用药已完成';
      if (all.length === 0) {
        countText = '今日暂无用药安排';
      } else if (pending.length > 0) {
        const doneCount: number = all.length - pending.length;
        countText = `已服 ${doneCount}/${all.length} · 待服 ${pending.length}`;
      }
      return {
        'med_list_str': JSON.stringify(cardItems),
        'med_time_1': nextTime,
        'med_count': countText
      };
    } catch (e) {
      hilog.error(0x0000, CARD_TAG, 'buildCardData ERROR %{public}s', JSON.stringify(e));
      return {
        'med_list_str': '[]',
        'med_time_1': '',
        'med_count': '打开应用同步今日用药'
      };
    }
  }
}
