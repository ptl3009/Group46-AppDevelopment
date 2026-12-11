// 文件路径：entry/src/main/ets/EntryFormAbility/EntryFormAbility.ets (注意你实际的文件夹名)
import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';

const PREF_NAME = 'form_prefs';
const FORM_IDS_KEY = 'active_form_ids';

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const formId = want.parameters![formInfo.FormParam.IDENTITY_KEY] as string;
    console.info('>>> 【卡片创建】onAddForm 触发, formId:', formId);

    try {
      const ctx = this.context.getApplicationContext();
      const pref = preferences.getPreferencesSync(ctx, { name: PREF_NAME });
      const raw = pref.getSync(FORM_IDS_KEY, '[]') as string;
      const ids = JSON.parse(raw) as string[];
      if (!ids.includes(formId)) {
        ids.push(formId);
        pref.putSync(FORM_IDS_KEY, JSON.stringify(ids));
        pref.flush();
        console.info('>>> 【卡片创建】成功存入 formId');
      }
    } catch (e) {
      console.error('>>> 【卡片创建】存 ID 失败:', e);
    }

    const obj: Record<string, string> = {
      'med_name_1': '打开应用同步数据',
      'med_time_1': '',
      'med_count': '今日暂无用药记录'
    };
    return formBindingData.createFormBindingData(obj);
  }

  onRemoveForm(formId: string): void {
    try {
      const ctx = this.context.getApplicationContext();
      const pref = preferences.getPreferencesSync(ctx, { name: PREF_NAME });
      const raw = pref.getSync(FORM_IDS_KEY, '[]') as string;
      const ids = (JSON.parse(raw) as string[]).filter(id => id !== formId);
      pref.putSync(FORM_IDS_KEY, JSON.stringify(ids));
      pref.flush();
      console.info('>>> 【卡片删除】移除 formId:', formId);
    } catch (e) {
      // ignore
    }
  }

  onUpdateForm(formId: string): void {
    try {
      const ctx = this.context.getApplicationContext();
      const pref = preferences.getPreferencesSync(ctx, { name: PREF_NAME });
      const snapshot = pref.getSync('med_snapshot', '') as string;
      if (snapshot) {
        const data = JSON.parse(snapshot) as Record<string, string>;
        formProvider.updateForm(formId, formBindingData.createFormBindingData(data)).catch((err: BusinessError) => {
          if (err.code === 16501001) {
            this.onRemoveForm(formId);
          }
        });
      }
    } catch (e) {
      // ignore
    }
  }
}