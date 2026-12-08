#!/bin/bash
# 一键重建越狱源索引：把新 deb 放进 debs/ 后运行本脚本即可
set -e
cd "$(dirname "$0")"

# 1. 扫描 deb 生成 Packages
dpkg-scanpackages -m debs /dev/null > dists/stable/main/binary-iphoneos-arm64/Packages 2>/dev/null

# 2. 后处理：保留简介（Description）；规范 Section；挂图标 Icon 与 SileoDepiction/Depiction
python3 - << 'PYPOST'
import os, re
BASE = 'https://zhabuloyo-cyber.github.io/sp'
# 缺 Name 字段的包（repack deb control 未带 Name），按包名补友好显示名
NAME_MAP = {
    'com.binglan.ccperspective': '控制中心放大镜',
    'com.binglan.filmphotos': '照片滤镜增强',
    'com.binglan.flexmusic': 'FlexMusic',
    'com.binglanqjsy.deb': '全局水印',
    'com.local.appstorebg': 'App Store 透明',
    'com.mrgcgamer.libgcuniversal': 'LibGcUniversal 通用库',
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
    # 规范 Section：控制中心/中文"插件"统一为 Tweaks，保留"微信"/"汽水音乐"/"Utilities"；缺失则补 Tweaks
    lines = [
        ('Section: Tweaks' if l.startswith('Section:') and l.split(': ',1)[1] not in ('微信','汽水音乐','Tweaks','Utilities')
         else l)
        for l in lines
    ]
    if not any(l.startswith('Section:') for l in lines):
        lines.append('Section: Tweaks')
    if m:
        pkg = m.group(1)
        # 微信注入类插件归入「微信」分类（与 com.dns.yierbubufresh 等同属微信桌宠）
        WEIXIN_PKGS = {'com.dns.yierbubu'}
        if pkg in WEIXIN_PKGS:
            lines = [('Section: 微信' if l.startswith('Section:') else l) for l in lines]
        # 补 Name：control 无 Name 时按映射表补友好显示名
        if not any(l.startswith('Name:') for l in lines) and pkg in NAME_MAP:
            lines.append(f'Name: {NAME_MAP[pkg]}')
        # 图标：icons/<包名>.png 存在即挂
        if os.path.exists(f'icons/{pkg}.png'):
            lines.append(f'Icon: {BASE}/icons/{pkg}.png')
        if os.path.exists(f'depictions/{pkg}.json'):
            url = f'{BASE}/depictions/{pkg}.json'
            lines.append(f'SileoDepiction: {url}')
            lines.append(f'Depiction: {url}')
    out.append('\n'.join(lines))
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
