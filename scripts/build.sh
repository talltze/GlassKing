#!/bin/zsh
# 构建「玻璃大王 (GlassKing)」未签名 / ad-hoc IPA
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
TARGET="arm64-apple-ios26.0"
MINVER="-miphoneos-version-min=26.0"
APPNAME="GlassKing"
BUILD="$ROOT/build"
VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
OUT="${GK_OUT:-$ROOT/../GlassKing_${VERSION}.ipa}"

rm -rf "$BUILD/obj" "$BUILD/swiftobj"
mkdir -p "$BUILD/obj" "$BUILD/swiftobj" "$BUILD/Payload/$APPNAME.app"

echo "== 1/5 编译 Objective-C =="
for f in Sources/ObjC/*.m Sources/ObjC/IoSBosed/*.m; do
  [ -e "$f" ] || continue
  b="$(basename "$f" .m)"
  xcrun --sdk iphoneos clang -arch arm64 $MINVER -isysroot "$SDK" -fobjc-arc -fmodules -O2 \
    -I "$ROOT/Sources/ObjC" -I "$ROOT/Sources/ObjC/IoSBosed" \
    -Wno-deprecated-declarations -Wno-arc-performSelector-leaks -Wno-format \
    -c "$f" -o "$BUILD/obj/$b.o"
done

# Zstandard 单文件库（facebook/zstd 1.5.7，BSD-3-Clause）
if [ -f Sources/ObjC/Vendor/Zstd/zstd.c ]; then
  xcrun --sdk iphoneos clang -arch arm64 $MINVER -isysroot "$SDK" -O2 \
    -I "$ROOT/Sources/ObjC/Vendor/Zstd" \
    -Wno-deprecated-declarations -Wno-format \
    -c "Sources/ObjC/Vendor/Zstd/zstd.c" -o "$BUILD/obj/zstd.o"
fi

echo "== 2/5 编译 SwiftUI =="
(cd "$BUILD/swiftobj" && xcrun swiftc -j 4 -sdk "$SDK" -target "$TARGET" -parse-as-library -O \
  -I "$ROOT/Sources/ObjC" -I "$ROOT/Sources/ObjC/IoSBosed" \
  -import-objc-header "$ROOT/Sources/GlassKing-Bridging-Header.h" \
  -module-name "$APPNAME" -Xfrontend -disable-sandbox -c "$ROOT"/Sources/Swift/*.swift)

echo "== 3/5 链接 =="
APP="$BUILD/Payload/$APPNAME.app"
rm -rf "$APP"
mkdir -p "$APP"
xcrun --sdk iphoneos clang -arch arm64 $MINVER -isysroot "$SDK" -o "$APP/$APPNAME" \
  "$BUILD"/obj/*.o "$BUILD"/swiftobj/*.o \
  -L "$SDK/usr/lib/swift" -Wl,-rpath,/usr/lib/swift \
  -framework UIKit -framework SwiftUI -framework Foundation -framework Security \
  -framework FileProvider -framework CoreGraphics -framework Combine -lz -lsqlite3 -lobjc -Wl,-ObjC

echo "== 4/5 组装应用包与图标 =="
cp Resources/Info.plist "$APP/Info.plist"
cp Resources/OpenSourceNotice.txt "$APP/OpenSourceNotice.txt"
cp LICENSE "$APP/LICENSE"
cp Resources/AppLogo.png "$APP/AppLogo.png"
cp Resources/GitHubMark.png "$APP/GitHubMark.png"
cp Resources/CoolapkIcon.png "$APP/CoolapkIcon.png"
cp Resources/iOS27Wallpaper.jpg "$APP/iOS27Wallpaper.jpg"
cp Resources/iOS27WallpaperLight.jpg "$APP/iOS27WallpaperLight.jpg"
for dic in Resources/DockIcons/*.png; do
  [ -f "$dic" ] || continue
  base="$(basename "$dic" .png)"
  cp "$dic" "$APP/DockIcon_${base}.png"
done
for ic in Resources/AppIcons/*.png; do
  [ -f "$ic" ] || continue
  base="$(basename "$ic" .png)"
  cp "$ic" "$APP/ModuleIcon_${base}.png"
done

xcrun actool "$ROOT/Resources/Assets.xcassets" --compile "$APP" --platform iphoneos \
  --target-device iphone --target-device ipad --minimum-deployment-target 26.0 --app-icon AppIcon \
  --output-partial-info-plist "$BUILD/IconInfo.plist"
test -s "$APP/Assets.car"
/usr/libexec/PlistBuddy -c "Delete :CFBundleIcons" "$APP/Info.plist" || true
/usr/libexec/PlistBuddy -c "Delete :CFBundleIcons~ipad" "$APP/Info.plist" || true
/usr/libexec/PlistBuddy -c "Merge '$BUILD/IconInfo.plist'" "$APP/Info.plist"

cp Resources/Assets.xcassets/AppIcon.appiconset/icon-180.png "$APP/AppIcon60x60@3x.png"
cp Resources/Assets.xcassets/AppIcon.appiconset/icon-152.png "$APP/AppIcon76x76@2x~ipad.png"
cp Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png "$APP/AppIcon1024.png"
cp Resources/XHS-activation-profile.json "$APP/XHS-activation-profile.json"
cp Resources/XHS-phone-profile.json "$APP/XHS-phone-profile.json"
cp Resources/AnimationManifest.json "$APP/AnimationManifest.json"
cp Resources/NativeIconManifest.json "$APP/NativeIconManifest.json"
if [ -d Resources/TabbarAnimation ]; then cp -R Resources/TabbarAnimation "$APP/TabbarAnimation"; fi
printf 'APPL????' > "$APP/PkgInfo"

echo "== 5/5 签名与打包 =="
ENTITLEMENTS="${GK_ENTITLEMENTS:-Resources/GlassKing.entitlements}"
if [ ! -f "$ENTITLEMENTS" ]; then echo "entitlements not found: $ENTITLEMENTS" >&2; exit 1; fi
codesign -f -s - --entitlements "$ENTITLEMENTS" "$APP"
codesign -dv "$APP" 2>&1 | head -5 || true
rm -f "$OUT"
(cd "$BUILD" && zip -qry "$OUT" "Payload")
echo "IPA: $OUT"
ls -lh "$OUT"
