#!/bin/bash
# 一键重建越狱源索引：把新 deb 放进 debs/ 后运行本脚本即可
set -e
cd "$(dirname "$0")"

# 1. 扫描 deb 生成 Packages
dpkg-scanpackages -m debs /dev/null > dists/stable/main/binary-ios-arm64/Packages 2>/dev/null
cp dists/stable/main/binary-ios-arm64/Packages dists/stable/main/binary-ios-arm/Packages
gzip -k -9 -f dists/stable/main/binary-ios-arm64/Packages
bzip2 -k -9 -f dists/stable/main/binary-ios-arm64/Packages
cp dists/stable/main/binary-ios-arm64/Packages.gz dists/stable/main/binary-ios-arm/Packages.gz
cp dists/stable/main/binary-ios-arm64/Packages Packages
gzip -k -9 -f Packages

# 2. 生成 Release（含校验和）
DATE=$(date -u -R)
FILES="dists/stable/main/binary-ios-arm/Packages dists/stable/main/binary-ios-arm/Packages.gz dists/stable/main/binary-ios-arm64/Packages dists/stable/main/binary-ios-arm64/Packages.gz dists/stable/main/binary-ios-arm64/Packages.bz2"
{
echo "Origin: 怂皮花蛋的插件源"
echo "Label: 怂皮花蛋的插件源"
echo "Suite: stable"
echo "Codename: stable"
echo "Version: 1.0"
echo "Architectures: ios-arm ios-arm64"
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

echo "重建完成：$(grep -c '^Package:' dists/stable/main/binary-ios-arm64/Packages) 个包"
