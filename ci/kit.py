#!/usr/bin/env python3
"""Đọc kit.json cho workflow.

  kit.py env                 -> ASC_KEY_ID, ASC_ISSUER_ID, APPLE_TEAM_ID (dạng KEY=VALUE, nối vào $GITHUB_ENV)
  kit.py app SLUG            -> thông tin app theo slug (thư mục apps/SLUG)
  kit.py bundle BUNDLE_ID    -> thông tin app theo Bundle ID (dùng khi thả IPA); thoát 1 nếu không có trong kit
  kit.py check               -> kiểm tra kit.json + thư mục app, in lỗi dễ hiểu
"""
import json
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def load():
    with open(os.path.join(ROOT, "kit.json"), encoding="utf-8") as f:
        return json.load(f)


def app_lines(a):
    return [f"BUNDLE_ID={a['bundle_id']}", f"APP_SLUG={a['slug']}", f"APP_DIR=apps/{a['slug']}",
            f"APP_NAME={a['name']}", f"APP_SCHEME={a['scheme']}", f"APP_EXECUTABLE={a.get('executable') or a['scheme']}",
            f"TF_GROUP={a.get('group') or 'Công khai'}", f"PROFILE_PREFIX=TF Kit {a['slug']}"]


def check(k):
    errs = []
    if k.get("team_id") and (not re.fullmatch(r"[A-Z0-9]{10}", k["team_id"]) or k["team_id"] == "ABCDE12345"):
        errs.append("team_id: Team ID 10 ký tự (developer.apple.com → Membership details), hoặc để trống để tự lấy")
    for a in k.get("accounts", []):
        if not re.fullmatch(r"[A-Z0-9]{10}", a.get("asc_key_id", "")) or not re.fullmatch(r"[0-9a-f-]{36}", a.get("asc_issuer_id", "")):
            errs.append(f"accounts '{a.get('name', '?')}': asc_key_id / asc_issuer_id sai dạng")
        if str(a.get("slot", "")) not in [str(i) for i in range(2, 10)]:
            errs.append(f"accounts '{a.get('name', '?')}': slot phải là số 2–9 (secret ASC_KEY_P8_<slot>)")
    if not re.fullmatch(r"[A-Z0-9]{10}", k.get("asc_key_id", "")) or k["asc_key_id"] == "XXXXXXXXXX":
        errs.append("asc_key_id: điền Key ID của App Store Connect API key")
    if not re.fullmatch(r"[0-9a-f-]{36}", k.get("asc_issuer_id", "")) or k["asc_issuer_id"].startswith("00000000"):
        errs.append("asc_issuer_id: điền Issuer ID (App Store Connect → Users and Access → Integrations)")
    c = k.get("review_contact", {})
    if not (k.get("contact_from_app") or os.environ.get("CONTACT_FROM_APP")) and (not c.get("email") or c["email"].endswith("example.com") or not c.get("phone")):
        errs.append("review_contact: điền tên, email, số điện thoại thật để Apple liên hệ khi duyệt")
    seen = set()
    for a in k.get("apps", []):
        s = a.get("slug", "")
        if not re.fullmatch(r"[a-z0-9-]+", s):
            errs.append(f"app '{s}': slug chỉ gồm chữ thường, số, dấu gạch")
        if s in seen:
            errs.append(f"app '{s}': slug bị trùng")
        seen.add(s)
        if not re.fullmatch(r"[A-Za-z0-9.-]+\.[A-Za-z0-9.-]+", a.get("bundle_id", "")):
            errs.append(f"app '{s}': bundle_id sai dạng (vd com.tenban.{s})")
        d = os.path.join(ROOT, "apps", s)
        for f in ("project.yml", "testflight.json"):
            if not os.path.exists(os.path.join(d, f)):
                errs.append(f"app '{s}': thiếu apps/{s}/{f}")
    return errs


def main():
    k = load()
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "env":
        print(f"ASC_KEY_ID={k['asc_key_id']}\nASC_ISSUER_ID={k['asc_issuer_id']}\nAPPLE_TEAM_ID={k['team_id']}")
        if k.get("contact_from_app"):
            print(f"CONTACT_FROM_APP={k['contact_from_app']}")
        print(f"AUTO_APPS={'1' if k.get('auto_apps') else ''}")
        print(f"EXCLUDE_APP_IDS={' '.join(k.get('exclude_app_ids', []))}")
    elif cmd == "app":
        a = next((x for x in k["apps"] if x["slug"] == sys.argv[2]), None)
        if not a:
            sys.exit(f"Không có app '{sys.argv[2]}' trong kit.json (các slug: {', '.join(x['slug'] for x in k['apps'])})")
        print("\n".join(app_lines(a)))
    elif cmd == "bundle":
        a = next((x for x in k["apps"] if x["bundle_id"] == sys.argv[2]), None)
        if not a:
            print(f"Bundle ID '{sys.argv[2]}' không có trong kit.json", file=sys.stderr)
            sys.exit(1)
        print("\n".join(app_lines(a)))
    elif cmd == "check":
        errs = check(k)
        for e in errs:
            print("::error::" + e)
        if errs:
            sys.exit(1)
        print("kit.json hợp lệ,", len(k["apps"]), "app")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
