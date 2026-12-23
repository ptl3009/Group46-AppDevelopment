#!/usr/bin/env python3
"""把 DevEco Studio 自动签名生成的 build-profile.json5 签名配置转存到本地忽略文件。

用法：
1. 在 DevEco Studio 中打开 File > Project Structure > Signing Configs，
   登录华为账号并点击「自动签名」，等 build-profile.json5 写入真实签名材料。
2. 在项目根目录运行：python tools/refresh-local-signing.py
3. 脚本会把签名配置写入 sign/local-signing.json（已被 .gitignore 忽略），
   并把 build-profile.json5 还原为 build-profile.template.json5 的占位模板。
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROFILE = os.path.join(ROOT, 'build-profile.json5')
TEMPLATE = os.path.join(ROOT, 'build-profile.template.json5')
OUT_DIR = os.path.join(ROOT, 'sign')
OUT_FILE = os.path.join(OUT_DIR, 'local-signing.json')


def strip_json5(text: str) -> str:
    text = re.sub(r'^\s*//.*$', '', text, flags=re.MULTILINE)
    text = re.sub(r'^\s*"//[^"]*"\s*:\s*".*?",?\s*$', '', text, flags=re.MULTILINE)
    text = re.sub(r',(\s*[}\]])', r'\1', text)
    return text


def main() -> int:
    if not os.path.isfile(PROFILE):
        print('找不到 build-profile.json5', file=sys.stderr)
        return 1
    try:
        data = json.loads(strip_json5(open(PROFILE, encoding='utf-8').read()))
    except Exception as exc:
        print(f'解析 build-profile.json5 失败：{exc}', file=sys.stderr)
        return 1

    configs = data.get('app', {}).get('signingConfigs', [])
    if not configs:
        print('build-profile.json5 中没有 signingConfigs，请先在 DevEco Studio 自动签名。', file=sys.stderr)
        return 1

    sc = configs[0]
    mat = sc.get('material', {})
    for key in ('certpath', 'profile', 'storeFile', 'keyPassword', 'storePassword'):
        val = str(mat.get(key, ''))
        if not val or '你的' in val:
            print(f'签名材料 {key} 仍是占位值，请先在 DevEco Studio 执行自动签名。', file=sys.stderr)
            return 1

    # 检查 profile 是否包含当前 bundleName，避免复制了旧包名的签名材料
    app_json = os.path.join(ROOT, 'AppScope', 'app.json5')
    match = re.search(r'"bundleName"\s*:\s*"([^"]+)"', open(app_json, encoding='utf-8').read())
    bundle = match.group(1) if match else ''
    prof = mat['profile']
    if not os.path.isabs(prof):
        prof = os.path.join(ROOT, prof)
    if bundle and os.path.isfile(prof):
        if bundle.encode('ascii', 'ignore') not in open(prof, 'rb').read():
            print(f'签名 profile 与当前包名 {bundle} 不匹配，请在 DevEco Studio 重新自动签名。',
                  file=sys.stderr)
            return 1

    os.makedirs(OUT_DIR, exist_ok=True)
    with open(OUT_FILE, 'w', encoding='utf-8') as fh:
        json.dump({'signingConfig': sc}, fh, ensure_ascii=False, indent=2)
        fh.write('\n')

    if os.path.isfile(TEMPLATE):
        with open(TEMPLATE, encoding='utf-8') as fh:
            template_text = fh.read()
        with open(PROFILE, 'w', encoding='utf-8') as fh:
            fh.write(strip_json5(template_text).lstrip('\r\n'))

    print('已写入 sign/local-signing.json，并把 build-profile.json5 还原为占位模板。')
    print('注意：sign/local-signing.json 与证书文件均不要提交到仓库。')
    return 0


if __name__ == '__main__':
    sys.exit(main())
