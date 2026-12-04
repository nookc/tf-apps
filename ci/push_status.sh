#!/bin/bash
# Ghi trạng thái TestFlight của mọi app ra nhánh tf-status (status.json) cho exe IPA Uploader đọc.
set -uo pipefail
"$PY" ci/tf_status.py "$RUNNER_TEMP/status.json" >/dev/null || { echo "::warning::Không lấy được trạng thái TestFlight"; exit 0; }
mkdir -p "$RUNNER_TEMP/st" && cp "$RUNNER_TEMP/status.json" "$RUNNER_TEMP/st/" && cd "$RUNNER_TEMP/st"
B="${STATUS_BRANCH:-tf-status}"; git init -q -b "$B" && git config user.name kit-ci && git config user.email kit-ci@users.noreply.github.com
git add status.json && git commit -q -m "TestFlight status"
git push -q -f "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}" "$B" || true
echo "Đã cập nhật trạng thái TestFlight."
