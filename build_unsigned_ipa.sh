#!/usr/bin/env bash
# 在 macOS + Xcode 环境下构建“未签名”IPA，供 TrollStore / AltStore 安装。
# 不需要任何 Apple 付费开发者账号：关闭代码签名后产出的 .app 直接打包成 IPA，
# TrollStore 安装时会利用 CoreTrust 漏洞永久重签；AltStore 可用免费 Apple ID 自签。
#
# 用法（本地 Mac）:
#   cd RunhuiToolboxIOS   # 本文件与 .xcodeproj 同级
#   ./build_unsigned_ipa.sh
#
# CI 中 GitHub Actions 也会调用本脚本。
set -euo pipefail

PROJ="RunhuiToolboxIOS.xcodeproj"
TARGET="RunhuiToolboxIOS"
CONFIG="Release"
DERIVED="build"

echo "== 当前 Xcode =="
xcodebuild -version

# 清理旧产物
rm -rf "$DERIVED" Payload
mkdir -p Payload

echo "== xcodebuild（关闭签名）=="
xcodebuild build \
  -project "$PROJ" \
  -target "$TARGET" \
  -configuration "$CONFIG" \
  -sdk iphoneos \
  -derivedDataPath "$DERIVED" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGN_STYLE=Manual \
  VALID_ARCHS="arm64" \
  ONLY_ACTIVE_ARCH=NO

APP_PATH=$(find "$DERIVED/Build/Products/$CONFIG-iphoneos" -name "$TARGET.app" -type d | head -n1)
if [ -z "$APP_PATH" ]; then
  echo "错误：未找到编译产物 $TARGET.app" >&2
  exit 1
fi
echo "找到产物: $APP_PATH"

# 确保完全未签名（移除可能残留的占位签名）
rm -rf "$APP_PATH/_CodeSignature" 2>/dev/null || true

cp -r "$APP_PATH" "Payload/"
IPA="RunhuiToolboxIOS-unsigned.ipa"
zip -r "$IPA" Payload >/dev/null
rm -rf Payload

echo "== 生成完成: $IPA =="
ls -lh "$IPA"
