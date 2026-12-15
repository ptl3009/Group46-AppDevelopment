import { appTasks, OhosAppContext, OhosPluginId } from '@ohos/hvigor-ohos-plugin';
import { getNode } from '@ohos/hvigor';
import * as fs from 'fs';
import * as path from 'path';

// 本机签名材料放在 sign/local-signing.json（已被 .gitignore 忽略），
// 通过 hook 注入构建配置，避免把证书路径和口令写进仓库的 build-profile.json5。
const rootNode = getNode(__filename);
rootNode.afterNodeEvaluate(node => {
  const localSigningFile: string = path.resolve(path.dirname(__filename), 'sign', 'local-signing.json');
  if (!fs.existsSync(localSigningFile)) {
    return;
  }
  try {
    const local: Record<string, Object> = JSON.parse(fs.readFileSync(localSigningFile, 'utf8')) as Record<string, Object>;
    const appContext = node.getContext(OhosPluginId.OHOS_APP_PLUGIN) as OhosAppContext;
    const opt = appContext.getBuildProfileOpt();
    opt['app']['signingConfigs'] = [local['signingConfig']];
    appContext.setBuildProfileOpt(opt);
  } catch (err) {
    console.error('[familyMedicine] 本地签名配置读取失败:', err);
  }
});

export default {
  system: appTasks,
  plugins: []
}
