#!/usr/bin/env bash
# DevClean build & kurulum scripti
# Kullanım:
#   ./build.sh            -> Release build al
#   ./build.sh install    -> build al + /Applications'a kur ve aç
#   ./build.sh dmg        -> build al + DevClean.dmg oluştur
#   Testler: xcodebuild test -project DevClean.xcodeproj -scheme DevClean
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="DevClean"
BUILD_DIR="build"
APP_PATH="$BUILD_DIR/Build/Products/Release/$APP_NAME.app"
MODE="${1:-build}"

command -v xcodegen >/dev/null || { echo "xcodegen bulunamadı: brew install xcodegen"; exit 1; }
command -v xcodebuild >/dev/null || { echo "Xcode komut satırı araçları gerekli"; exit 1; }

echo "▶ Xcode projesi oluşturuluyor..."
xcodegen generate

echo "▶ Release build alınıyor..."
xcodebuild -project "$APP_NAME.xcodeproj" -scheme "$APP_NAME" \
  -configuration Release -derivedDataPath "$BUILD_DIR" build -quiet

[ -d "$APP_PATH" ] || { echo "Build başarısız: $APP_PATH yok"; exit 1; }
# Sabit kimlikle imzala: ad-hoc imzada Tam Disk Erişimi izni her derlemede kaybolur
SIGN_ID="${DEVCLEAN_SIGN_ID:-$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')}"
if [ -n "$SIGN_ID" ]; then
  codesign --force --sign "$SIGN_ID" "$APP_PATH" || echo "⚠ İmzalanamadı; Tam Disk Erişimi izni her kurulumda yenilenmeli"
fi
echo "✔ Build hazır: $APP_PATH"

case "$MODE" in
  install)
    echo "▶ /Applications'a kuruluyor..."
    pkill -x "$APP_NAME" 2>/dev/null || true
    rm -rf "/Applications/$APP_NAME.app"
    cp -R "$APP_PATH" /Applications/
    xattr -dr com.apple.quarantine "/Applications/$APP_NAME.app" 2>/dev/null || true
    open "/Applications/$APP_NAME.app"
    echo "✔ Kuruldu ve açıldı."
    ;;
  dmg)
    echo "▶ DMG oluşturuluyor..."
    STAGE="$(mktemp -d)"
    cp -R "$APP_PATH" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    rm -f "$APP_NAME.dmg"
    hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "$APP_NAME.dmg" >/dev/null
    rm -rf "$STAGE"
    echo "✔ $APP_NAME.dmg oluşturuldu."
    ;;
  build) ;;
  *) echo "Bilinmeyen mod: $MODE (build|install|dmg)"; exit 1 ;;
esac
