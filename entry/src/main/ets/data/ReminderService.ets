import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { DoseSlots } from '../common/AppUtils';

export class ReminderService {
  private static asked: boolean = false;

  private static async store(context: common.UIAbilityContext): Promise<preferences.Preferences> {
    return await preferences.getPreferences(context, 'reminders');
  }

  private static async ensureNotificationEnabled(context: common.UIAbilityContext): Promise<void> {
    if (ReminderService.asked) {
      return;
    }
    ReminderService.asked = true;
    try {
      const enabled: boolean = await notificationManager.isNotificationEnabled();
      if (!enabled) {
        await notificationManager.requestEnableNotification(context);
      }
    } catch {
      // 用户拒绝开启通知时，站内消息与打卡仍可用。
    }
  }

  private static nextTrigger(hour: number, minute: number): reminderAgentManager.LocalDateTime {
    const now: Date = new Date();
    const target: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate(), hour, minute, 0);
    if (target.getTime() <= now.getTime()) {
      target.setDate(target.getDate() + 1);
    }
    const value: reminderAgentManager.LocalDateTime = {
      year: target.getFullYear(),
      month: target.getMonth() + 1,
      day: target.getDate(),
      hour: target.getHours(),
      minute: target.getMinutes(),
      second: 0
    };
    return value;
  }

  static async cancelMedicine(context: common.UIAbilityContext, medicineId: number): Promise<void> {
    const store: preferences.Preferences = await ReminderService.store(context);
    const all: Object = await store.getAll();
    const record: Record<string, Object> = all as Record<string, Object>;
    const prefix: string = `rem_${medicineId}_`;
    const keys: string[] = Object.keys(record);
    for (let i = 0; i < keys.length; i += 1) {
      if (keys[i].indexOf(prefix) !== 0) {
        continue;
      }
      const value: Object = record[keys[i]];
      if (typeof value === 'number') {
        try {
          await reminderAgentManager.cancelReminder(value);
        } catch {
          // 提醒可能已被系统回收，忽略。
        }
      }
      await store.delete(keys[i]);
    }
    await store.flush();
  }

  static async syncMedicine(context: common.UIAbilityContext, medicineId: number, name: string,
    memberName: string, slots: string[]): Promise<void> {
    await ReminderService.cancelMedicine(context, medicineId);
    if (medicineId <= 0 || slots.length === 0) {
      return;
    }
    await ReminderService.ensureNotificationEnabled(context);
    const store: preferences.Preferences = await ReminderService.store(context);
    for (let i = 0; i < slots.length; i += 1) {
      const slot: string = slots[i];
      try {
        const request: reminderAgentManager.ReminderRequestCalendar = {
          reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
          dateTime: ReminderService.nextTrigger(DoseSlots.hourOf(slot), DoseSlots.minuteOf(slot)),
          daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
          title: `用药时间 · ${name}`,
          content: `${slot} ${DoseSlots.timeOf(slot)} · ${memberName.length > 0 ? memberName : '通用药'}，回到家庭药箱记录是否服用`,
          notificationId: medicineId * 10 + i
        };
        const reminderId: number = await reminderAgentManager.publishReminder(request);
        await store.put(`rem_${medicineId}_${slot}`, reminderId);
      } catch {
        // 单个时段发布失败（如提醒数量达上限）时跳过，不影响其余时段。
      }
    }
    await store.flush();
  }
}
