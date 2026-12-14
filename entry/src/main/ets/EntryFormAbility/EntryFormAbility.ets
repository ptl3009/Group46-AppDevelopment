// 桌面卡片扩展：负责卡片创建/删除时的 formId 登记，以及被动刷新时推送实时用药数据
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { FormPushUtil } from '../common/FormPushUtil';

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const formId = want.parameters![formInfo.FormParam.IDENTITY_KEY] as string;
    console.info('>>> 【卡片创建】onAddForm 触发, formId:', formId);

    // 登记 formId 后立刻推送一次实时数据，避免新卡片一直显示占位文案。
    FormPushUtil.addFormId(this.context, formId).then(() => {
      FormPushUtil.pushToday(this.context, formId);
    });

    // form_dimension 在卡片生命周期内不变：2*2 = "2*2"，2*4 = "2*4"
    const dimension: string = String(want.parameters?.[formInfo.FormParam.DIMENSION_KEY] ?? '2*2');
    const obj: Record<string, string> = {
      'med_list_str': '[]',
      'med_time_1': '',
      'med_count': '正在同步今日用药…',
      'form_dimension': dimension
    };
    return formBindingData.createFormBindingData(obj);
  }

  onRemoveForm(formId: string): void {
    FormPushUtil.removeFormId(this.context, formId);
  }

  onUpdateForm(formId: string): void {
    // 定时刷新走统一入口，从数据库重新查询今日待服清单，而不是回放旧快照。
    FormPushUtil.pushToday(this.context, formId);
  }

  onFormEvent(formId: string, message: string): void {
    // 卡片上点击「打卡」按钮触发：解析药品 ID 与时段，写库后回刷卡片。
    FormPushUtil.handleCardCheck(this.context, message);
  }
}
