#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

if [[ ! -d "$ROOT_DIR/FocalFit.xcodeproj" ]]; then
  echo "错误：当前目录下没有找到 FocalFit.xcodeproj"
  exit 1
fi

echo "Xcode 版本："
xcodebuild -version

BUILD_DIR="$ROOT_DIR/build"
rm -rf "$BUILD_DIR"

echo "开始编译未签名 iPhone App..."
xcodebuild \
  -project "$ROOT_DIR/FocalFit.xcodeproj" \
  -target FocalFit \
  -sdk iphoneos \
  -configuration Release \
  SYMROOT="$BUILD_DIR" \
  CONFIGURATION_BUILD_DIR="$BUILD_DIR/Products" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build

APP_PATH="$BUILD_DIR/Products/FocalFit.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "错误：没有找到编译产物 FocalFit.app"
  find "$BUILD_DIR" -maxdepth 4 -type d
  exit 1
fi

rm -rf "$BUILD_DIR/Payload"
mkdir -p "$BUILD_DIR/Payload"
cp -R "$APP_PATH" "$BUILD_DIR/Payload/"

cd "$BUILD_DIR"
ditto -c -k --sequesterRsrc --keepParent Payload FocalFit-unsigned.ipa

echo
echo "完成：$BUILD_DIR/FocalFit-unsigned.ipa"
