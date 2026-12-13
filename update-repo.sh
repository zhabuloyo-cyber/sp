#!/bin/bash
# 一键重建越狱源索引：把新 deb 放进 debs/ 后运行本脚本即可
set -e
cd "$(dirname "$0")"

# 1. 扫描 deb 生成 Packages
dpkg-scanpackages -m debs /dev/null > dists/stable/main/binary-iphoneos-arm64/Packages 2>/dev/null

# 2. 后处理：保留简介（Description）；规范 Section；挂图标 Icon 与 SileoDepiction/Depiction
python3 - << 'PYPOST'
import os, re, hashlib
BASE = 'https://zhabuloyo-cyber.github.io/sp'
# 图标 URL 带内容 md5 版本号：图标文件一变 URL 就变，强制 Sileo/浏览器破缓存刷新
def icon_url(pkg):
    p = f'icons/{pkg}.png'
    if not os.path.exists(p):
        return None
    v = hashlib.md5(open(p, 'rb').read()).hexdigest()[:8]
    return f'{BASE}/icons/{pkg}.png?v={v}'
# 缺 Name 字段的包（repack deb control 未带 Name），按包名补友好显示名
NAME_MAP = {
    'com.binglan.ccperspective': '控制中心放大镜',
    'com.binglan.filmphotos': '照片滤镜增强',
    'com.binglan.flexmusic': 'FlexMusic',
    'com.binglanqjsy.deb': '全局水印Pro',
    'com.local.appstorebg': 'App Store 透明',
    'com.mrgcgamer.libgcuniversal': 'LibGcUniversal 通用库',
    'com.nahtedetihw.n95': 'N95（Apple Music 专辑封面遮罩）',
    'com.nahtedetihw.n95themepack': 'N95 主题包',
    'com.nahtedetihw.n95themepackv2': 'N95 主题包 V2',
}
# 简介覆盖：只保留功能介绍，去掉技术实现与修复日志（详情页展示用）
DESC_OVERRIDE = {
    'com.nahtedetihw.n95': 'N95：为 Apple Music 的专辑封面加上遮罩美化，让播放界面更有质感。',
    'com.nahtedetihw.n95themepack': 'N95 官方主题包：搭配 N95 使用的主题素材合集。',
    'com.nahtedetihw.n95themepackv2': 'N95 官方主题包 V2：N95 的第二代主题素材合集。',
    'com.dns.yierbubu': '一二布布桌宠：让一二和布布住进微信陪你玩。互动——眼睛跟着手指看、拖熊跟跑（拎起来四肢乱蹬）、点熊摸头/连点挠痒（支持自定义台词包）、双指拉开两只熊/捏合抱抱、投喂食物从天而降（今日投喂统计）、两熊靠近拥抱、没人理自己玩、闲置趴下睡觉；装扮——墨镜/围巾/圣诞帽/生日帽；玩法——摇一摇手机、早安晚安问候、节日撒花彩蛋、充电欢呼、耳机插入起舞、切后台挥手拜拜、低电量喊饿、微信切回前台挥手「回来啦」；办公——转椅+键盘场景，打字时熊爪交替敲键盘、键帽点亮（面板可开关）；长按宠物弹卡片式设置面板。',
    'com.dns.kuropet': 'KuroCat桌宠：12 只猫猫住进微信陪你玩。猫猫——小黑猫/布偶猫/大橘猫/三花猫/奶牛猫/暹罗猫/灰猫/白猫/德文猫/美短猫/狸花猫/大肥鱼，随时换；互动——打字时猫猫跟手敲键盘、猛滑时握鼠标、闲置触发彩蛋；玩法——多猫交接、隐藏猫猫（摇一摇恢复）、锁定位置（拖不动不游走）；隐私——密码防偷窥、仅聊天界面显示；点胶囊弹设置面板（换猫/布局/音效/隐私/缩放）。',
    'com.dns.yierbubufresh': '源版一二布布：一二和布布住进微信陪你玩。画面——透明悬浮窗、原版 Canvas 手绘，不挡聊天；互动——打字时跟手敲键盘、猛滑时握鼠标；操作——拖动换位置、长按弹菜单（换班/投影/显隐/缩放），随时让两只熊躲起来。',
    'com.xmmm.xmzs': '熊猫助手：头像与输入动作自定义、字体替换、表情与消息缓存、消息去重、通知手势、截图设置、悬浮按钮与增强菜单等功能。',
    'com.kaku.appletavatarcustom': '强子助手：微信小程序头像与资料卡自定义，内置多套统计模板，支持聊天时间、个人页与工具栏区域美化。',
}
# 元数据覆盖：按包名改显示名/作者（deb 不重打包，哈希不变）
META_OVERRIDE = {
    'com.xmmm.xmzs': {'Name': '熊猫助手', 'Author': '熊猫', 'Maintainer': '熊猫'},
    'com.kaku.appletavatarcustom': {'Name': '强子助手', 'Author': '强子', 'Maintainer': '强子'},
    'com.kaku.minishelf': {'Author': '强子', 'Maintainer': '强子'},
}
# 分类覆盖：按包名指定 Section（deb 不重打包，哈希不变）
# 「软件」分类：应用类/独立功能包统一归到这里，不再混在 Tweaks 里
SECTION_OVERRIDE = {
    'com.dns.yierbubu': '微信',
    'com.dyskin.tweak': '抖音',
}
src = 'dists/stable/main/binary-iphoneos-arm64/Packages'
blocks = open(src).read().split('\n\n')
out = []
for b in blocks:
    if not b.strip():
        continue
    m = re.search(r'^Package: (.+)$', b, re.M)
    # 保留 Description（包简介，Sileo 包名下方显示）；仅去掉 deb 自带的旧 Icon 外链（统一改挂本地图标）
    lines = [l for l in b.split('\n') if not l.startswith('Icon:')]
    # 规范 Section：控制中心/中文"插件"统一为 Tweaks，保留"微信"/"抖音"/"汽水音乐"/"软件"/"Utilities"；缺失则补 Tweaks
    lines = [
        ('Section: Tweaks' if l.startswith('Section:') and l.split(': ',1)[1] not in ('微信','抖音','汽水音乐','软件','Tweaks','Utilities')
         else l)
        for l in lines
    ]
    if not any(l.startswith('Section:') for l in lines):
        lines.append('Section: Tweaks')
    if m:
        pkg = m.group(1)
        # 分类覆盖：微信/抖音等按包名指定（Tweaks 默认，特殊分类在这里改）
        if pkg in SECTION_OVERRIDE:
            sec = SECTION_OVERRIDE[pkg]
            lines = [(f'Section: {sec}' if l.startswith('Section:') else l) for l in lines]
        # 补 Name：control 无 Name 时按映射表补友好显示名
        if not any(l.startswith('Name:') for l in lines) and pkg in NAME_MAP:
            lines.append(f'Name: {NAME_MAP[pkg]}')
        # 覆盖简介：去掉技术实现与修复日志，只留功能介绍（deb 不重打包，哈希不变）
        if pkg in DESC_OVERRIDE:
            nl = []
            skip_cont = False
            for l in lines:
                if l.startswith('Description:'):
                    nl.append('Description: ' + DESC_OVERRIDE[pkg])
                    skip_cont = True
                    continue
                if skip_cont and l.startswith(' '):
                    continue
                skip_cont = False
                nl.append(l)
            lines = nl
        # 覆盖元数据：Name / Author / Maintainer（存在则改，缺失则补）
        if pkg in META_OVERRIDE:
            for key, val in META_OVERRIDE[pkg].items():
                if any(l.startswith(key + ':') for l in lines):
                    lines = [(f'{key}: {val}' if l.startswith(key + ':') else l) for l in lines]
                else:
                    lines.append(f'{key}: {val}')
        # 图标：icons/<包名>.png 存在即挂（带内容 md5 破缓存）
        _iu = icon_url(pkg)
        if _iu:
            lines.append(f'Icon: {_iu}')
        if os.path.exists(f'depictions/{pkg}.json'):
            url = f'{BASE}/depictions/{pkg}.json'
            lines.append(f'SileoDepiction: {url}')
            lines.append(f'Depiction: {url}')
    out.append('\n'.join(lines))

# 追加 IPA「软件」条目：files/*.ipa 不经 dpkg-scanpackages，此处手动生成 Packages 条目
import zipfile, hashlib, glob, plistlib
def _ipa_entries():
    ents = []
    for path in sorted(glob.glob('files/*.ipa')):
        try:
            with zipfile.ZipFile(path) as z:
                plist_name = next(n for n in z.namelist()
                                  if re.match(r'^Payload/[^/]+\.app/Info\.plist$', n))
                info = plistlib.loads(z.read(plist_name))
        except Exception as e:
            print('跳过 IPA（无法读取元数据）:', path, e)
            continue
        bid = info.get('CFBundleIdentifier')
        if not bid:
            continue
        name = info.get('CFBundleDisplayName') or info.get('CFBundleName') or bid
        ver = info.get('CFBundleShortVersionString') or info.get('CFBundleVersion') or '1.0'
        raw = open(path, 'rb').read()
        ent = [
            'Package: ' + bid,
            'Name: ' + name,
            'Version: ' + ver,
            'Architecture: iphoneos-arm64',
            'Section: 软件',
            'Description: ' + name + '（IPA 安装包，需使用 TrollStore 安装）。',
            'Filename: ' + path,
            'Size: ' + str(len(raw)),
            'MD5sum: ' + hashlib.md5(raw).hexdigest(),
            'SHA1: ' + hashlib.sha1(raw).hexdigest(),
            'SHA256: ' + hashlib.sha256(raw).hexdigest(),
        ]
        _iu = icon_url(bid)
        if _iu:
            ent.append('Icon: ' + _iu)
        ents.append('\n'.join(ent))
    return ents
out.extend(_ipa_entries())
open(src, 'w').write('\n\n'.join(out) + '\n')
PYPOST

# 3. 复制与压缩（所有副本字节一致）
cp dists/stable/main/binary-iphoneos-arm64/Packages dists/stable/main/binary-iphoneos-arm/Packages
gzip -k -9 -f dists/stable/main/binary-iphoneos-arm64/Packages
bzip2 -k -9 -f dists/stable/main/binary-iphoneos-arm64/Packages
cp dists/stable/main/binary-iphoneos-arm64/Packages.gz dists/stable/main/binary-iphoneos-arm/Packages.gz
cp dists/stable/main/binary-iphoneos-arm64/Packages Packages
cp dists/stable/main/binary-iphoneos-arm64/Packages.gz Packages.gz
cp dists/stable/main/binary-iphoneos-arm64/Packages.bz2 Packages.bz2

# 4. 生成 dists Release（含校验和，在所有最终文件生成之后计算）
DATE=$(date -u -R)
FILES="dists/stable/main/binary-iphoneos-arm/Packages dists/stable/main/binary-iphoneos-arm/Packages.gz dists/stable/main/binary-iphoneos-arm64/Packages dists/stable/main/binary-iphoneos-arm64/Packages.gz dists/stable/main/binary-iphoneos-arm64/Packages.bz2"
{
echo "Origin: 怂皮花蛋的插件源"
echo "Label: 怂皮花蛋的插件源"
echo "Suite: stable"
echo "Codename: stable"
echo "Version: 1.0"
echo "Architectures: iphoneos-arm iphoneos-arm64"
echo "Components: main"
echo "Description: 怂皮花蛋个人制作的 iOS 越狱插件源（rootless）"
echo "Date: $DATE"
echo "MD5Sum:"
for f in $FILES; do printf " %s %8d %s\n" "$(md5sum $f | cut -d' ' -f1)" "$(stat -c%s $f)" "$f"; done
echo "SHA1:"
for f in $FILES; do printf " %s %8d %s\n" "$(sha1sum $f | cut -d' ' -f1)" "$(stat -c%s $f)" "$f"; done
echo "SHA256:"
for f in $FILES; do printf " %s %8d %s\n" "$(sha256sum $f | cut -d' ' -f1)" "$(stat -c%s $f)" "$f"; done
} > dists/stable/Release

# 5. 根目录扁平 Release：标准 flat 格式（checksum 只列裸 Packages 文件，与 Chariz 等主流源一致）。
#    若混入 dists/... 前缀路径，客户端在根 Release 中按架构匹配可用 Packages 时会失败，
#    报 "Didn't find available architectures"。
{
echo "Origin: 怂皮花蛋的插件源"
echo "Label: 怂皮花蛋的插件源"
echo "Suite: stable"
echo "Codename: stable"
echo "Version: 1.0"
echo "Architectures: iphoneos-arm iphoneos-arm64"
echo "Components: main"
echo "Description: 怂皮花蛋个人制作的 iOS 越狱插件源（rootless）"
echo "Date: $DATE"
echo "MD5Sum:"
for f in Packages Packages.gz Packages.bz2; do printf " %s %8d %s\n" "$(md5sum $f | cut -d' ' -f1)" "$(stat -c%s $f)" "$f"; done
echo "SHA1:"
for f in Packages Packages.gz Packages.bz2; do printf " %s %8d %s\n" "$(sha1sum $f | cut -d' ' -f1)" "$(stat -c%s $f)" "$f"; done
echo "SHA256:"
for f in Packages Packages.gz Packages.bz2; do printf " %s %8d %s\n" "$(sha256sum $f | cut -d' ' -f1)" "$(stat -c%s $f)" "$f"; done
} > Release

echo "重建完成：$(grep -c '^Package:' dists/stable/main/binary-iphoneos-arm64/Packages) 个包"
