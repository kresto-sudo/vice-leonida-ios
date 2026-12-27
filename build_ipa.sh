#!/usr/bin/env bash
set -euo pipefail

rm -rf build
mkdir -p build/Payload

xcodebuild \
  -project ViceLeonida.xcodeproj \
  -scheme ViceLeonida \
  -configuration Release \
  -sdk iphoneos \
  -destination "generic/platform=iOS" \
  -derivedDataPath build/DerivedData \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  AD_HOC_CODE_SIGNING_ALLOWED=YES \
  build

cp -R build/DerivedData/Build/Products/Release-iphoneos/ViceLeonida.app build/Payload/
(cd build && zip -qr ViceLeonida-unsigned.ipa Payload)

echo "Built: build/ViceLeonida-unsigned.ipa"
