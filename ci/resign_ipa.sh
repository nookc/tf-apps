#!/bin/bash
# Ký lại một IPA đã build sẵn (chưa ký hoặc ký bằng chứng chỉ khác) bằng chứng chỉ phân phối tạm,
# đặt Bundle ID cho khớp app đích, chỉnh số build / số phiên bản / tên hiển thị,
# nâng iOS tối thiểu lên 13, để tải lên TestFlight.
#
# Dùng: resign_ipa.sh <ipa-vào> <ipa-ra> <bundle-id-đích> <số-build> <profile> <tên-chứng-chỉ> [số-phiên-bản] [tên-hiển-thị]
set -euo pipefail

IPA_IN="$1"; IPA_OUT="$2"; WANT_BID="$3"; BUILD_NO="$4"; PROFILE="$5"; IDENTITY="$6"; SET_VER="${7:-}"; SET_NAME="${8:-}"
IPA_OUT="$(cd "$(dirname "$IPA_OUT")" && pwd)/$(basename "$IPA_OUT")"
PB=/usr/libexec/PlistBuddy

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
unzip -q "$IPA_IN" -d "$WORK"
APP=$(ls -d "$WORK"/Payload/*.app 2>/dev/null | head -1)
test -n "$APP" || { echo "::error::IPA không có Payload/*.app"; exit 2; }

BID=$("$PB" -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
echo "Bundle ID trong IPA: $BID"
if [ "$BID" != "$WANT_BID" ]; then
  # Đặt Bundle ID app chính cho khớp app đích, và đổi theo prefix cho các bundle con
  # (extension, Watch app) — bundle con phải nằm trong app mới, nếu không Apple từ chối.
  "$PB" -c "Set :CFBundleIdentifier $WANT_BID" "$APP/Info.plist"
  while IFS= read -r -d '' PL; do
    [ "$PL" = "$APP/Info.plist" ] && continue
    for K in CFBundleIdentifier WKAppBundleIdentifier WKCompanionAppBundleIdentifier; do
      CUR=$("$PB" -c "Print :$K" "$PL" 2>/dev/null || echo "")
      case "$CUR" in
        "$BID") "$PB" -c "Set :$K $WANT_BID" "$PL";;
        "$BID".*) "$PB" -c "Set :$K ${WANT_BID}${CUR#$BID}" "$PL";;
      esac
    done
  done < <(find "$APP" -name Info.plist -print0)
  echo "Bundle ID: $BID -> $WANT_BID"
  BID="$WANT_BID"
fi

# Chỉ chỉnh SỐ BUILD cho cao hơn lần trước (để Apple không từ chối vì trùng/nhỏ hơn).
"$PB" -c "Set :CFBundleVersion $BUILD_NO" "$APP/Info.plist"
if [ -n "$SET_VER" ]; then
  OLD=$("$PB" -c 'Print :CFBundleShortVersionString' "$APP/Info.plist" 2>/dev/null || echo "?")
  "$PB" -c "Set :CFBundleShortVersionString $SET_VER" "$APP/Info.plist" 2>/dev/null \
    || "$PB" -c "Add :CFBundleShortVersionString string $SET_VER" "$APP/Info.plist"
  echo "Số phiên bản: $OLD -> $SET_VER"
fi
# Khai mã hoá (export compliance). Thiếu khai thì Apple không cho đưa build cho người thử bên ngoài:
# "Build is not in an externally assignable state" / MISSING_EXPORT_COMPLIANCE.
# Đặt false = app chỉ dùng mã hoá chuẩn của iOS (HTTPS), không cần giấy phép xuất khẩu.
# App có mã hoá riêng thì phải tự khai trên App Store Connect, đặt EXPORT_ENCRYPTION=1 để bỏ qua bước này.
if [ "${EXPORT_ENCRYPTION:-0}" = "1" ]; then
  echo "Khai mã hoá: bỏ qua (EXPORT_ENCRYPTION=1), tự khai trên App Store Connect."
else
  CUR=$("$PB" -c 'Print :ITSAppUsesNonExemptEncryption' "$APP/Info.plist" 2>/dev/null || echo "")
  if [ -z "$CUR" ]; then
    "$PB" -c "Add :ITSAppUsesNonExemptEncryption bool false" "$APP/Info.plist"
    echo "Khai mã hoá: thêm ITSAppUsesNonExemptEncryption = false"
  else
    echo "Khai mã hoá: đã có sẵn ($CUR)"
  fi
fi
# Apple chỉ nhận app có iOS tối thiểu >= 13 (từ 9/2026): nâng MinimumOSVersion nếu thấp hơn
MINOS=$("$PB" -c 'Print :MinimumOSVersion' "$APP/Info.plist" 2>/dev/null || echo "")
if [ -n "$MINOS" ] && [ "${MINOS%%.*}" -lt 13 ] 2>/dev/null; then
  "$PB" -c "Set :MinimumOSVersion 13.0" "$APP/Info.plist"
  echo "iOS tối thiểu: $MINOS -> 13.0"
fi
SDKV=$("$PB" -c 'Print :DTPlatformVersion' "$APP/Info.plist" 2>/dev/null || echo "?")
echo "IPA build bằng SDK iOS $SDKV"
if [ -n "$SET_NAME" ]; then
  OLDN=$("$PB" -c 'Print :CFBundleDisplayName' "$APP/Info.plist" 2>/dev/null || echo "?")
  "$PB" -c "Set :CFBundleDisplayName $SET_NAME" "$APP/Info.plist" 2>/dev/null \
    || "$PB" -c "Add :CFBundleDisplayName string $SET_NAME" "$APP/Info.plist"
  # bản dịch tên trong *.lproj/InfoPlist.strings sẽ đè tên mới -> bỏ dòng CFBundleDisplayName ở đó
  for f in "$APP"/*.lproj/InfoPlist.strings; do
    [ -f "$f" ] || continue
    plutil -remove CFBundleDisplayName "$f" 2>/dev/null || true
  done
  echo "Tên hiển thị: $OLDN -> $SET_NAME"
fi
VER=$("$PB" -c 'Print :CFBundleShortVersionString' "$APP/Info.plist")
echo "Đặt số build: $BUILD_NO (phiên bản $VER)"

# Nhúng provisioning profile phân phối, lấy entitlements từ chính profile.
cp "$PROFILE" "$APP/embedded.mobileprovision"
security cms -D -i "$PROFILE" > "$WORK/prof.plist"
"$PB" -x -c 'Print :Entitlements' "$WORK/prof.plist" > "$WORK/ent.plist"

# Ký: khung và dylib con trước, rồi tới app.
if [ -d "$APP/Frameworks" ]; then
  find "$APP/Frameworks" -maxdepth 1 \( -name '*.framework' -o -name '*.dylib' \) -print0 |
    while IFS= read -r -d '' f; do
      codesign --force --timestamp --sign "$IDENTITY" "$f"
    done
fi
codesign --force --timestamp --entitlements "$WORK/ent.plist" --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"
echo "Ký hợp lệ."

rm -f "$IPA_OUT"
( cd "$WORK" && zip -qry "$IPA_OUT" Payload )
echo "Đã tạo IPA đã ký: $IPA_OUT"
