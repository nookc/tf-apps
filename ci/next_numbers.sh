#!/bin/bash
# Tính số build + số phiên bản. In ra (nối vào GITHUB_ENV): BUILD_NO, VERSION
#   next_numbers.sh <phiên-bản-muốn (có thể rỗng)> <số-build-muốn (có thể rỗng)> <phiên-bản-mặc-định-nếu-app-chưa-có-build>
# - Số build: luôn lớn hơn build cao nhất đã có (không bao giờ trùng). Muốn số cụ thể thì truyền vào, miễn lớn hơn.
# - Số phiên bản: để trống = giữ phiên bản đang có trên TestFlight (KHÔNG phải chờ Apple duyệt lại).
set -euo pipefail
WANT_V="${1:-}"; WANT_B="${2:-}"; DEFAULT_V="${3:-1.0}"
N=$("$PY" ci/asc.py next-build)
if [[ "$WANT_B" =~ ^[0-9]{1,9}$ ]]; then
  if [ "$WANT_B" -ge "$N" ]; then N=$WANT_B; else echo "::warning::Số build $WANT_B không lớn hơn build đã có, dùng $N."; fi
fi
V="${WANT_V#v}"; V="${V#V}"
if [ -n "$V" ] && ! [[ "$V" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]; then echo "::error::Số phiên bản '$V' sai dạng (vd 1.0.1)"; exit 1; fi
[ -z "$V" ] && V=$("$PY" ci/asc.py latest-version)
[ -z "$V" ] && V="$DEFAULT_V"
echo "BUILD_NO=$N" >> "$GITHUB_ENV"
echo "VERSION=$V" >> "$GITHUB_ENV"
echo "Sẽ dùng: phiên bản $V, build $N"
