#!/bin/bash
# 一键重建越狱源索引：把新 deb 放进 debs/ 后运行本脚本即可
set -e
cd "$(dirname "$0")"

# 1. 扫描 deb 生成 Packages
dpkg-scanpackages -m debs /dev/null > dists/stable/main/binary-iphoneos-arm64/Packages 2>/dev/null
cp dists/stable/main/binary-iphoneos-arm64/Packages dists/stable/main/binary-iphoneos-arm/Packages
gzip -k -9 -f dists/stable/main/binary-iphoneos-arm64/Packages
bzip2 -k -9 -f dists/stable/main/binary-iphoneos-arm64/Packages
cp dists/stable/main/binary-iphoneos-arm64/Packages.gz dists/stable/main/binary-iphoneos-arm/Packages.gz
cp dists/stable/main/binary-iphoneos-arm64/Packages Packages
gzip -k -9 -f Packages
bzip2 -k -9 -f Packages

# 2. 生成 Release（含校验和）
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
cp dists/stable/Release Release
# 根 Release 追加根路径条目（legacy 客户端精确匹配用）
python3 - << 'PYADD'
import re
rel = open('dists/stable/Release').read()
def add_root(m):
    lines = m.group(0).rstrip('\n').split('\n')
    out = list(lines)
    picks = {}
    for ln in lines:
        if ln.startswith(' ') and 'binary-iphoneos-arm64' in ln:
            name = ln.split()[2].rsplit('/',1)[-1]
            picks[name] = ln
    for name in ('Packages','Packages.gz','Packages.bz2'):
        if name in picks:
            h, sz, _ = picks[name].split()
            out.append(' %s %s %s' % (h, sz.rjust(8), name))
    return '\n'.join(out) + '\n'
rel = re.sub(r'(MD5Sum:\n(?: .+\n)+|SHA1:\n(?: .+\n)+|SHA256:\n(?: .+\n)+)', add_root, rel)
open('Release','w').write(rel)
PYADD

# 3. 后处理：删除简介（Description），若 depictions/<包名>.json 存在则挂 SileoDepiction
python3 - << 'PYPOST'
import os, re
src = 'dists/stable/main/binary-iphoneos-arm64/Packages'
blocks = open(src).read().split('\n\n')
out = []
for b in blocks:
    if not b.strip():
        continue
    m = re.search(r'^Package: (.+)$', b, re.M)
    lines = [l for l in b.split('\n') if not l.startswith('Description:')]
    if m and os.path.exists(f'depictions/{m.group(1)}.json'):
        url = f'https://zhabuloyo-cyber.github.io/supidan-repo/depictions/{m.group(1)}.json'
        lines.append(f'SileoDepiction: {url}')
        lines.append(f'Depiction: {url}')
    out.append('\n'.join(lines))
open(src, 'w').write('\n\n'.join(out) + '\n')
PYPOST
cp dists/stable/main/binary-iphoneos-arm64/Packages dists/stable/main/binary-iphoneos-arm/Packages
gzip -k -9 -f dists/stable/main/binary-iphoneos-arm64/Packages
bzip2 -k -9 -f dists/stable/main/binary-iphoneos-arm64/Packages
cp dists/stable/main/binary-iphoneos-arm64/Packages.gz dists/stable/main/binary-iphoneos-arm/Packages.gz
cp dists/stable/main/binary-iphoneos-arm64/Packages Packages
gzip -k -9 -f Packages
bzip2 -k -9 -f Packages
python3 - << 'PYADD2'
import re
rel = open('dists/stable/Release').read()
def add_root(m):
    lines = m.group(0).rstrip('\n').split('\n')
    picks = {}
    for ln in lines:
        if ln.startswith(' ') and 'binary-iphoneos-arm64' in ln:
            name = ln.split()[2].rsplit('/',1)[-1]
            picks[name] = ln
    for name in ('Packages','Packages.gz','Packages.bz2'):
        if name in picks:
            h, sz, _ = picks[name].split()
            lines.append(' %s %s %s' % (h, sz.rjust(8), name))
    return '\n'.join(lines) + '\n'
rel = re.sub(r'(MD5Sum:\n(?: .+\n)+|SHA1:\n(?: .+\n)+|SHA256:\n(?: .+\n)+)', add_root, rel)
open('Release','w').write(rel)
PYADD2
cp dists/stable/Release Release

echo "重建完成：$(grep -c '^Package:' dists/stable/main/binary-iphoneos-arm64/Packages) 个包"
