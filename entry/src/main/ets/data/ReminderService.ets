import { common } from '@kit.AbilityKit';
import { ReminderSyncResult } from '../common/AppUtils';
import { CalendarReminder } from './CalendarReminder';

// 系统级用药提醒统一入口。
// 代理提醒（reminderAgentManager）在手机端受平台管控：三方应用需在 AGC 申请开放能力，
// 且 debug 签名即使获批也报 1700002（真机已验证）。因此遵循官方 FAQ，
// 以 Calendar Kit 的日程提醒替代，对外方法名保持不变。
export class ReminderService {
  static async syncMedicine(context: common.UIAbilityContext): Promise<ReminderSyncResult> {
    return await CalendarReminder.rebuild(context);
  }

  static async rebuildAll(context: common.UIAbilityContext): Promise<ReminderSyncResult> {
    return await CalendarReminder.rebuild(context);
  }
}
