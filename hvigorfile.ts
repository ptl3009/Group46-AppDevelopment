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
    const config = local['signingConfig'] as Record<string, Object>;
    const material = config?.['material'] as Record<string, string> | undefined;
    const appJson: string = path.resolve(path.dirname(__filename), 'AppScope', 'app.json5');
    const bundleMatch = fs.existsSync(appJson)
      ? fs.readFileSync(appJson, 'utf8').match(/"bundleName"\s*:\s*"([^"]+)"/)
      : null;
    const bundleName = bundleMatch ? bundleMatch[1] : '';
    const profilePath = material?.['profile'];
    if (bundleName && profilePath && fs.existsSync(profilePath)) {
      const profileText = fs.readFileSync(profilePath).toString('latin1');
      if (!profileText.includes(bundleName)) {
        console.error(`[familyMedicine] 本机签名材料与当前包名 ${bundleName} 不匹配，请在 DevEco Studio 重新执行自动签名，然后运行 python tools/refresh-local-signing.py 更新 sign/local-signing.json。`);
      }
    }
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
