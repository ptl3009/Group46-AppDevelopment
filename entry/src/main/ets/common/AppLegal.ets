// 隐私合规统一配置：主体信息与公网政策链接集中在此，上架前替换占位符即可。
// 对应的可托管 HTML 位于 docs/release/privacy-policy.html 与 user-agreement.html。
import { bundleManager, common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';

export interface LegalConfig {
  appName: string;
  developerName: string;
  contactEmail: string;
  effectiveDate: string;
  privacyPolicyUrl: string;
  userAgreementUrl: string;
}

export const LEGAL_CONFIG: LegalConfig = {
  appName: '超能药管家',
  developerName: '【西安交通大学《移动应用开发》课程组】',
  contactEmail: '【puahtaylee@stu.xjtu.edu.cn】',
  effectiveDate: '【23/12/2026】',
  privacyPolicyUrl: '【请填写隐私政策公网 URL】',
  userAgreementUrl: '【请填写用户协议公网 URL】'
};

const PRIVACY_KEY: string = 'privacy_accepted';

export async function appVersionName(): Promise<string> {
  try {
    const info: bundleManager.BundleInfo = await bundleManager.getBundleInfoForSelf(
      bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
    return info.versionName;
  } catch {
    return '1.0.0';
  }
}

export async function isPrivacyAccepted(context: common.Context): Promise<boolean> {
  try {
    const store: preferences.Preferences = await preferences.getPreferences(context, 'app_state');
    return await store.get(PRIVACY_KEY, false) as boolean;
  } catch {
    return false;
  }
}

export async function setPrivacyAccepted(context: common.Context, accepted: boolean): Promise<void> {
  try {
    const store: preferences.Preferences = await preferences.getPreferences(context, 'app_state');
    await store.put(PRIVACY_KEY, accepted);
    await store.flush();
  } catch {
    // 写入失败时保持未同意状态，下次启动重新确认。
  }
}

export function privacyPolicyParagraphs(): string[] {
  return [
    `生效日期：${LEGAL_CONFIG.effectiveDate}`,
    `开发者/运营主体：${LEGAL_CONFIG.developerName}`,
    `联系方式：${LEGAL_CONFIG.contactEmail}`,
    '一、我们如何收集与使用信息',
    '本应用为单机离线工具，不设账号、无需登录，不收集姓名、手机号、位置、通讯录等个人信息，也不采集任何药品信息用于分析或上传。你登记的药品名称、有效期、分类、备注、照片、家庭成员称呼、服用时段与打卡记录，全部仅保存在你当前设备的本地存储中，供本应用自身功能使用。',
    '二、权限说明',
    '本应用不申请联网权限，不会联网传输数据，未集成第三方统计、广告或联网分析组件。为按你设置的服药时段弹出系统提醒，本应用会申请日历读写权限，仅在系统日历中写入用药提醒日程；你可以拒绝该权限，拒绝后应用内的清单、盘点与打卡功能仍可正常使用。选择照片时由系统选择器完成，本应用不读取整个相册。',
    '三、数据存储与销毁',
    '所有数据仅保存在你的设备内，不上传至任何服务器。卸载本应用即清除全部本地数据，无法恢复；如需在卸载前备份，请自行记录。桌面服务卡片仅从本机读取并展示当日用药信息。',
    '四、第三方与信息共享',
    '本应用不向任何第三方共享、转让或公开你的数据。',
    '五、未成年人保护',
    '本应用不面向未成年人提供注册或收集信息的服务，也不会主动收集未成年人个人信息。',
    '六、政策更新与联系',
    '若未来版本变更数据处理方式，我们将在本页及应用内同步更新并重新征得你的同意。如对隐私保护有疑问或需要行使相关权利，请联系上述邮箱。',
    '七、特别说明',
    '本应用仅用于家庭药品台账管理，不提供诊断、处方、剂量或用药建议，相关内容请以药品说明书和专业人士意见为准。'
  ];
}

export function userAgreementParagraphs(): string[] {
  return [
    `生效日期：${LEGAL_CONFIG.effectiveDate}`,
    `开发者/运营主体：${LEGAL_CONFIG.developerName}`,
    `联系方式：${LEGAL_CONFIG.contactEmail}`,
    '一、服务说明',
    '本应用提供家庭药品登记、效期查看与盘点、成员归属标记、每日服药提醒与打卡记录、月度分析报告及桌面卡片等本地工具功能，全部在设备本地运行，无需联网与登录。',
    '二、使用规范',
    '请按实际情况登记药品信息，并自行核对有效期与实物状态。你应妥善保管设备与本地数据，因设备遗失、系统清理或卸载应用导致的数据丢失，由你自行承担。',
    '三、免责声明',
    '本应用仅作台账与提醒辅助，不提供医疗诊断、处方、剂量计算或用药建议，不构成任何医疗意见。所有用药决策请以药品说明书、医师或药师指导为准；提醒未送达或打卡记录缺失不应作为服药依据。',
    '四、知识产权',
    '本应用及其界面、文案、图标等内容的知识产权归开发者所有，未经许可不得用于商业用途。',
    '五、协议变更',
    '本应用更新时可能调整本协议，更新后的协议将在应用内展示，继续使用即视为接受。',
    '六、争议处理与联系',
    '如对本协议有疑问，请通过上述联系邮箱沟通。'
  ];
}
