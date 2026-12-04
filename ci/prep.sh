#!/bin/bash
# Chuẩn bị chung cho mọi workflow: Python + key App Store Connect + cấu hình từ kit.json + tìm app.
#   prep.sh slug <slug>        (build từ mã nguồn)
#   prep.sh bundle <bundle-id> (thả IPA)
#   prep.sh none               (chỉ key + cấu hình chung)
# Ghi ra GITHUB_ENV: PY, ASC_KEY_ID, ASC_ISSUER_ID, APPLE_TEAM_ID, ASC_KEY_PATH, và (nếu có app) BUNDLE_ID, APP_*, TF_GROUP, APP_ID,
# ACCOUNT_NAME (tài khoản Apple có app này), MAIN_ASC_* (tài khoản chính, để chép liên hệ duyệt)
set -euo pipefail
MODE="$1"; ARG="${2:-}"
python3 -m venv "$RUNNER_TEMP/venv" >/dev/null
"$RUNNER_TEMP/venv/bin/pip" install -q pyjwt cryptography
PY="$RUNNER_TEMP/venv/bin/python"
echo "PY=$PY" >> "$GITHUB_ENV"
"$PY" ci/kit.py check
"$PY" ci/kit.py env | tee -a "$GITHUB_ENV" > "$RUNNER_TEMP/kitenv"
loadenv() { while IFS='=' read -r k v; do [ -n "$k" ] && export "$k=$v"; done < "$1"; }
loadenv "$RUNNER_TEMP/kitenv"
# Key của mọi tài khoản Apple (secret ASC_KEY_P8 + ASC_KEY_P8_<KEY ID>); thiếu hết thì dừng với hướng dẫn
"$PY" ci/acct.py write
KEY="$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8"
echo "ASC_KEY_PATH=$KEY" >> "$GITHUB_ENV"
export ASC_KEY_PATH="$KEY"

case "$MODE" in
  none) exit 0;;
  slug) "$PY" ci/kit.py app "$ARG" > "$RUNNER_TEMP/appenv";;
  bundle)
    if ! "$PY" ci/kit.py bundle "$ARG" > "$RUNNER_TEMP/appenv" 2>/dev/null; then
      if [ -z "${AUTO_APPS:-}" ]; then
        echo "::error::IPA có Bundle ID '$ARG' không có trong kit.json. Thêm app vào kit.json trước (hoặc build lại đúng Bundle ID)."
        exit 1
      fi
      # Tự nhận: app có sẵn trên App Store Connect với đúng Bundle ID này (không có mã nguồn trong repo)
      SLUG="${ARG##*.}"
      printf 'BUNDLE_ID=%s\nAPP_SLUG=%s\nAPP_DIR=\nAPP_NAME=%s\nAPP_SCHEME=\nAPP_EXECUTABLE=\nTF_GROUP=Công khai\nPROFILE_PREFIX=TF Kit %s\n' \
        "$ARG" "$SLUG" "$SLUG" "$SLUG" > "$RUNNER_TEMP/appenv"
      AUTO_FOUND=1
    fi;;
esac
cat "$RUNNER_TEMP/appenv" >> "$GITHUB_ENV"
loadenv "$RUNNER_TEMP/appenv"
# Chọn tài khoản Apple đang có app này (nhiều tài khoản trong 1 repo); app chưa có ở đâu thì dùng tài khoản chính
"$PY" ci/acct.py pick "$BUNDLE_ID" > "$RUNNER_TEMP/acctenv"
cat "$RUNNER_TEMP/acctenv" >> "$GITHUB_ENV"
loadenv "$RUNNER_TEMP/acctenv"

[ -z "${AUTO_FOUND:-}" ] && "$PY" ci/asc.py ensure-bundle "TF Kit $APP_SLUG"
APP_ID=$("$PY" ci/asc.py find-app)
if [ -z "$APP_ID" ]; then
  cat <<MSG
::error::Chưa có app '$APP_NAME' trên App Store Connect.
Bundle ID $BUNDLE_ID đã được đăng ký. Giờ tạo app (làm 1 lần, khoảng 1 phút):
  appstoreconnect.apple.com → Apps → dấu + → New App
  • Platforms: iOS   • Name: $APP_NAME (tên phải chưa ai dùng trên App Store)
  • Primary Language: Vietnamese   • Bundle ID: chọn $BUNDLE_ID
  • SKU: $APP_SLUG   • User Access: Full Access
Bấm Create rồi chạy lại workflow này.
MSG
  exit 1
fi
for X in ${EXCLUDE_APP_IDS:-}; do
  if [ "$X" = "$APP_ID" ]; then echo "::error::App $APP_ID nằm trong exclude_app_ids của kit.json, không tải lên."; exit 1; fi
done
echo "APP_ID=$APP_ID" >> "$GITHUB_ENV"
echo "App: $APP_NAME · $BUNDLE_ID · id $APP_ID · tài khoản $ACCOUNT_NAME"
