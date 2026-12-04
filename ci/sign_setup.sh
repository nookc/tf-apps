#!/bin/bash
# Tạo chứng chỉ Apple Distribution + provisioning profile App Store TẠM cho BUNDLE_ID, nạp vào keychain tạm.
# Thu hồi chứng chỉ tạm của lần chạy trước (ghi ở nhánh ci-cert) để không vượt giới hạn 3 chứng chỉ của Apple.
# Chỉ đụng đúng chứng chỉ / profile do kit này tạo.
#
# Cần: PY, ASC_*, BUNDLE_ID, PROFILE_PREFIX, GITHUB_TOKEN, GITHUB_REPOSITORY, RUNNER_TEMP
# Ghi ra GITHUB_ENV: KEYCHAIN, SIGN_IDENTITY, PROFILE_NAME, PROFILE_PATH
set -euo pipefail
D="$RUNNER_TEMP/sign"; mkdir -p "$D"
REMOTE="https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}"

# 1. Thu hồi chứng chỉ tạm lần trước (mỗi tài khoản Apple một file state-<KEY ID>.json)
SF="state-${ASC_KEY_ID}.json"
mkdir -p "$D/state"
if git -C "$D/state" init -q -b ci-cert && git -C "$D/state" fetch -q "$REMOTE" ci-cert 2>/dev/null; then
  git -C "$D/state" checkout -q FETCH_HEAD -- . 2>/dev/null || true
  # file cũ state.json (trước khi có nhiều tài khoản) là của tài khoản chính
  if [ ! -f "$D/state/$SF" ] && [ -f "$D/state/state.json" ] && [ "${MAIN_ASC_KEY_ID:-$ASC_KEY_ID}" = "$ASC_KEY_ID" ]; then
    git -C "$D/state" mv -f state.json "$SF" 2>/dev/null || mv "$D/state/state.json" "$D/state/$SF"
  fi
  [ -f "$D/state/$SF" ] && "$PY" ci/asc.py prune "$D/state/$SF" || true
fi

# 2. Tạo mới (nếu Apple báo đã đủ chứng chỉ thì dọn chứng chỉ tạm CI còn sót ở nơi khác rồi thử lại)
if ! "$PY" ci/asc.py setup "$D" > "$D/out.txt" 2> "$D/err.txt"; then
  cat "$D/err.txt" >&2
  if grep -q "current Distribution certificate\|maximum number" "$D/err.txt"; then
    echo "Đủ giới hạn chứng chỉ của Apple → dọn chứng chỉ tạm cũ của CI rồi thử lại"
    "$PY" ci/asc.py prune-ci
    "$PY" ci/asc.py setup "$D" > "$D/out.txt"
  else
    exit 1
  fi
fi
PROFILE_NAME=$(grep '^profile_name=' "$D/out.txt" | cut -d= -f2-)
UUID=$(grep '^profile_uuid=' "$D/out.txt" | cut -d= -f2-)

# 3. Lưu lại để lần sau thu hồi (kể cả khi các bước sau lỗi)
cp "$D/state.json" "$D/state/$SF"
( cd "$D/state" && git config user.name kit-ci && git config user.email kit-ci@users.noreply.github.com \
  && git add -A && git commit -q -m "chứng chỉ tạm ${GITHUB_RUN_ID:-}" && git push -q -f "$REMOTE" HEAD:ci-cert )

# 4. Keychain tạm
/usr/bin/openssl x509 -inform DER -in "$D/dist.cer" -out "$D/dist.pem"
P12PW=$(/usr/bin/openssl rand -hex 12)
/usr/bin/openssl pkcs12 -export -inkey "$D/dist.key" -in "$D/dist.pem" -out "$D/dist.p12" -passout "pass:$P12PW"
KC="$RUNNER_TEMP/kit.keychain-db"; KCPW=$(/usr/bin/openssl rand -hex 12)
security create-keychain -p "$KCPW" "$KC"
security set-keychain-settings -lut 21600 "$KC"
security unlock-keychain -p "$KCPW" "$KC"
curl -fsSL https://www.apple.com/certificateauthority/AppleWWDRCAG3.cer -o "$D/wwdr.cer" && security import "$D/wwdr.cer" -k "$KC" || true
security import "$D/dist.p12" -k "$KC" -P "$P12PW" -T /usr/bin/codesign -T /usr/bin/security
security list-keychains -d user -s "$KC" $(security list-keychains -d user | tr -d '"')
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KCPW" "$KC" >/dev/null
IDENTITY=$(security find-identity -v -p codesigning "$KC" | grep -o '"Apple Distribution:[^"]*"' | head -1 | tr -d '"')

# 5. Cài profile cho xcodebuild
for d in "$HOME/Library/MobileDevice/Provisioning Profiles" "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"; do
  mkdir -p "$d"; cp "$D/dist.mobileprovision" "$d/$UUID.mobileprovision"
done

{
  echo "KEYCHAIN=$KC"
  echo "SIGN_IDENTITY=$IDENTITY"
  echo "PROFILE_NAME=$PROFILE_NAME"
  echo "PROFILE_PATH=$D/dist.mobileprovision"
} >> "$GITHUB_ENV"
echo "Chứng chỉ ký: $IDENTITY · profile: $PROFILE_NAME"
