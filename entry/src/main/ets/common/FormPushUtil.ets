// 文件路径：entry/src/main/ets/common/FormPushUtil.ets
import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';

const PREF_NAME = 'form_prefs';
const FORM_IDS_KEY = 'active_form_ids';
const SNAPSHOT_KEY = 'med_snapshot';

export class FormPushUtil {
  static async pushMedication(
    context: common.UIAbilityContext,
    medName: string,
    medTime: string,
    medCount: string
  ): Promise<void> {
    const cardData: Record<string, string> = {
      'med_list_str': medName || '[]', // 改成这个
      'med_time_1': medTime || '',
      'med_count': medCount || '今日暂无用药记录'
    };

    try {
      const appContext = context.getApplicationContext();
      const pref = await preferences.getPreferences(appContext, PREF_NAME);

      await pref.put(SNAPSHOT_KEY, JSON.stringify(cardData));
      await pref.flush();

      const raw = await pref.get(FORM_IDS_KEY, '[]') as string;
      const formIds: string[] = JSON.parse(raw) as string[];

      console.info('>>> 【推送开始】formIds:', raw);

      for (const id of formIds) {
        const bindingData = formBindingData.createFormBindingData(cardData);
        try {
          await formProvider.updateForm(id, bindingData);
          console.info('>>> 【更新成功】formId:', id);
        } catch (err) {
          const e = err as BusinessError;
          console.error('>>> 【更新失败】formId:', id, '错误码:', e.code);
        }
      }
    } catch (e) {
      console.error('>>> 【推送异常】:', e);
    }
  }
}