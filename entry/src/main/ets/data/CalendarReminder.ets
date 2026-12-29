import { calendarManager } from '@kit.CalendarKit';
import { abilityAccessCtrl, common, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppDate, DoseSlots, ReminderSyncResult } from '../common/AppUtils';
import { Medicine, MedicineQuery, MedicineRepository } from './MedicineRepository';

// 用药提醒写入应用专属的本地日历账户，由系统日历托管到点弹横幅。
// 官方指引：代理提醒（reminderAgentManager）在手机端受平台管控、需邮件申请开放能力，
// 三方应用推荐以 Calendar Kit 日程提醒替代（读写日历为 normal 权限，调试签名可用）。
export class CalendarReminder {
  private static readonly ACCOUNT: calendarManager.CalendarAccount = {
    name: 'family_medicine_reminders',
    type: calendarManager.CalendarType.LOCAL,
    displayName: '超能药管家用药提醒'
  };

  private static async ensurePermission(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const perms: Permissions[] = ['ohos.permission.READ_CALENDAR', 'ohos.permission.WRITE_CALENDAR'];
      const result: PermissionRequestResult =
        await atManager.requestPermissionsFromUser(context, perms);
      for (let i = 0; i < result.authResults.length; i += 1) {
        if (result.authResults[i] !== 0) {
          return false;
        }
      }
      return true;
    } catch {
      return false;
    }
  }

  private static async getOrCreateCalendar(mgr: calendarManager.CalendarManager): Promise<calendarManager.Calendar | null> {
    try {
      return await mgr.getCalendar(CalendarReminder.ACCOUNT);
    } catch {
      try {
        return await mgr.createCalendar(CalendarReminder.ACCOUNT);
      } catch {
        return null;
      }
    }
  }

  // 事件开始时间的秒与毫秒必须为 0，否则系统日历不触发提醒（官方 FAQ 规格）。
  private static startAt(hour: number, minute: number): number {
    const now: Date = new Date();
    let ts: number = new Date(now.getFullYear(), now.getMonth(), now.getDate(), hour, minute, 0, 0).getTime();
    if (ts <= now.getTime()) {
      ts += 86400000;
    }
    return ts;
  }

  private static monthEndTs(month: string): number {
    const parts: string[] = month.split('-');
    const year: number = Number.parseInt(parts[0], 10);
    const mon: number = Number.parseInt(parts[1], 10);
    return new Date(year, mon, 0, 23, 59, 0, 0).getTime();
  }

  static async rebuild(context: common.UIAbilityContext): Promise<ReminderSyncResult> {
    const result: ReminderSyncResult = {
      published: 0, failed: 0, skipped: 0, notifyOpen: true, channel: 'calendar', errorText: ''
    };
    const granted: boolean = await CalendarReminder.ensurePermission(context);
    if (!granted) {
      result.errorText = '日历权限未允许，提醒未能同步到系统日历';
      return result;
    }
    let mgr: calendarManager.CalendarManager | null = null;
    try {
      mgr = calendarManager.getCalendarManager(context);
    } catch {
      result.errorText = '日历服务不可用';
      return result;
    }
    if (mgr === null) {
      result.errorText = '日历服务不可用';
      return result;
    }
    const calendar: calendarManager.Calendar | null = await CalendarReminder.getOrCreateCalendar(mgr);
    if (calendar === null) {
      result.errorText = '用药提醒日历账户创建失败';
      return result;
    }
    try {
      const config: calendarManager.CalendarConfig = { enableReminder: true, color: '#287451' };
      await calendar.setConfig(config);
    } catch {
      // 配置失败不影响事件写入。
    }
    // 全量重建：清空本账户（仅本应用专属日历，不动用户系统日历）后重发。
    try {
      const old: calendarManager.Event[] = await calendar.getEvents();
      for (let i = 0; i < old.length; i += 1) {
        const id: number | undefined = old[i].id;
        if (id !== undefined) {
          try {
            await calendar.deleteEvent(id);
          } catch {
            // 单条删除失败跳过。
          }
        }
      }
    } catch {
      // 查询失败时继续发布新事件。
    }
    const items: Medicine[] = await MedicineRepository.list(context, new MedicineQuery());
    const current: string = AppDate.currentMonth();
    for (let i = 0; i < items.length; i += 1) {
      const item: Medicine = items[i];
      const slots: string[] = AppDate.splitSlots(item.doseSlots);
      if (slots.length === 0) {
        continue;
      }
      if (item.expiryMonth < current) {
        result.skipped += slots.length;
        continue;
      }
      const expire: number = CalendarReminder.monthEndTs(item.expiryMonth);
      for (let j = 0; j < slots.length; j += 1) {
        if (result.published >= 60) {
          result.skipped += 1;
          continue;
        }
        const slot: string = slots[j];
        const start: number = CalendarReminder.startAt(DoseSlots.hourOf(slot), DoseSlots.minuteOf(slot));
        const event: calendarManager.Event = {
          title: `用药时间 · ${item.name}`,
          type: calendarManager.EventType.NORMAL,
          startTime: start,
          endTime: start + 10 * 60 * 1000,
          description: `${DoseSlots.display(slot)} · ${item.memberName.length > 0 ? item.memberName : '通用药'}，回到超能药管家记录是否服用`,
          reminderTime: [0],
          recurrenceRule: {
            recurrenceFrequency: calendarManager.RecurrenceFrequency.DAILY,
            expire: expire
          }
        };
        try {
          await calendar.addEvent(event);
          result.published += 1;
        } catch (err) {
          result.failed += 1;
          const e: BusinessError = err as BusinessError;
          result.errorText = '部分提醒未能写入系统日历，请检查日历权限后重试';
        }
      }
    }
    return result;
  }
}
