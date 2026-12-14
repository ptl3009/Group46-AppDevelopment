// 文件路径：entry/src/main/ets/common/FormPushUtil.ets
// 桌面卡片的唯一数据出口：主页面打卡、应用启动、系统定时刷新、卡片内打卡都走这里，
// 保证卡片拿到的是实时查询结果，而不是会过期的旧快照。
import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { MedicineRepository, TodayMedItem } from '../data/MedicineRepository';
import { AppDate, DoseSlots } from './AppUtils';

const CARD_TAG = 'CardDiag';

const PREF_NAME = 'form_prefs';
const FORM_IDS_KEY = 'active_form_ids';
const SNAPSHOT_KEY = 'med_snapshot';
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
      const appContext = context.getApplicationContext();
      const pref = await preferences.getPreferences(appContext, PREF_NAME);
      await pref.put(SNAPSHOT_KEY, JSON.stringify(cardData));
      await pref.flush();

      const raw = await pref.get(FORM_IDS_KEY, '[]') as string;
      const allIds = JSON.parse(raw) as string[];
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
   * {"medicineId":3,"slots":"早餐后,晚餐后"}；兼容外层带 params 的封装。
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
    try {
      const pref = await preferences.getPreferences(context.getApplicationContext(), PREF_NAME);
      const raw = await pref.get(FORM_IDS_KEY, '[]') as string;
      const ids = (JSON.parse(raw) as string[]).filter((id: string) => id !== formId);
      await pref.put(FORM_IDS_KEY, JSON.stringify(ids));
      await pref.flush();
    } catch (e) {
      console.error('>>> 【卡片 ID 清理失败】:', JSON.stringify(e));
    }
  }

  /** 登记新卡片；重复添加时不产生重复 ID。 */
  static async addFormId(context: common.Context, formId: string): Promise<void> {
    try {
      const pref = await preferences.getPreferences(context.getApplicationContext(), PREF_NAME);
      const raw = await pref.get(FORM_IDS_KEY, '[]') as string;
      const ids = JSON.parse(raw) as string[];
      if (!ids.includes(formId)) {
        ids.push(formId);
        await pref.put(FORM_IDS_KEY, JSON.stringify(ids));
        await pref.flush();
      }
    } catch (e) {
      console.error('>>> 【卡片 ID 登记失败】:', JSON.stringify(e));
    }
  }

  /** 从数据库实时组装卡片数据，同时作为离线快照落地。 */
  private static async buildCardData(context: common.Context): Promise<Record<string, string>> {
    try {
      const all: TodayMedItem[] = await MedicineRepository.getTodayMedications(context);
      // 全部药品都推给卡片（页数稳定），卡片按 done 区分完成/待服
      const cardItems: CardMedPayload[] = all.map((item: TodayMedItem): CardMedPayload => ({
        name: item.name,
        time: item.time,
        medicineId: item.medicineId,
        slots: item.slots,
        done: item.done
      }));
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
