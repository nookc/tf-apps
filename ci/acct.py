#!/usr/bin/env python3
"""Nhiều tài khoản Apple Developer trong một repo kit.

Tài khoản chính: team_id / asc_key_id / asc_issuer_id ở đầu kit.json, key trong secret ASC_KEY_P8.
Tài khoản thêm (tối đa 8): kit.json "accounts": [{"name", "slot" (2–9), "asc_key_id", "asc_issuer_id", "team_id"(tuỳ chọn)}],
key trong secret ASC_KEY_P8_<slot> (exe IPA Uploader tự thêm khi bấm "Thêm tài khoản").
Workflow truyền key qua biến P8, P8_2 … P8_9; không in key ra log.

  acct.py write              ghi key của mọi tài khoản ra ~/.appstoreconnect/private_keys
  acct.py pick BUNDLE_ID     in biến (KEY=VALUE) của tài khoản đang có app này (không có: tài khoản chính)
"""
import json
import os
import sys
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
KEYDIR = os.path.expanduser("~/.appstoreconnect/private_keys")


def kit():
    return json.load(open(os.path.join(HERE, "..", "kit.json"), encoding="utf-8"))


def secrets():
    s = {"ASC_KEY_P8": os.environ.get("P8", "")}
    for i in range(2, 10):
        s[f"ASC_KEY_P8_{i}"] = os.environ.get(f"P8_{i}", "")
    return s


def accounts(k=None):
    k = k or kit()
    acs = [{"name": k.get("account_name") or "Tài khoản chính", "key_id": k["asc_key_id"], "issuer": k["asc_issuer_id"],
            "team": k.get("team_id", ""), "secret": "ASC_KEY_P8", "main": True}]
    for a in k.get("accounts", []):
        if a.get("asc_key_id") and a["asc_key_id"] != k["asc_key_id"] and str(a.get("slot", "")) in [str(i) for i in range(2, 10)]:
            acs.append({"name": a.get("name") or a["asc_key_id"], "key_id": a["asc_key_id"], "issuer": a["asc_issuer_id"],
                        "team": a.get("team_id", ""), "secret": f"ASC_KEY_P8_{a['slot']}", "main": False})
    for a in acs:
        a["path"] = os.path.join(KEYDIR, f"AuthKey_{a['key_id']}.p8")
    return acs


def write_all():
    """Ghi key ra file; trả về các tài khoản có key."""
    import writekey
    s, ok = secrets(), []
    for a in accounts():
        raw = s.get(a["secret"], "")
        if not raw:
            print(f"::warning::Tài khoản '{a['name']}' chưa có secret {a['secret']}, bỏ qua.", file=sys.stderr)
            continue
        try:
            writekey.write(raw, a["path"])
        except SystemExit as e:
            print(f"::warning::Key của tài khoản '{a['name']}' lỗi: {e}", file=sys.stderr)
            continue
        ok.append(a)
    return ok


def use(a):
    os.environ.update(ASC_KEY_ID=a["key_id"], ASC_ISSUER_ID=a["issuer"], ASC_KEY_PATH=a["path"])
    if not a.get("team"):
        a["team"] = detect_team()
    os.environ["APPLE_TEAM_ID"] = a["team"] or ""


def detect_team():
    import asc
    st, r = asc.call_raw("GET", "/bundleIds?limit=1&fields[bundleIds]=seedId")
    d = (r or {}).get("data") or []
    return d[0]["attributes"].get("seedId", "") if st < 300 and d else ""


def find_app(bundle):
    import asc
    q = urllib.parse.urlencode({"filter[bundleId]": bundle, "fields[apps]": "name,bundleId"})
    st, r = asc.call_raw("GET", f"/apps?{q}")
    return next((x for x in (r or {}).get("data", []) if x["attributes"]["bundleId"] == bundle), None) if st < 300 else None


def pick(bundle, acs=None):
    """Tài khoản có app với Bundle ID này; không thấy thì theo trường 'account' của app trong kit.json
    (asc_key_id của tài khoản chứa app — hữu ích khi app chưa tồn tại ở đâu để workflow đăng ký
    Bundle ID đúng team); vẫn không có thì tài khoản chính (hoặc tài khoản đầu tiên có key)."""
    acs = acs if acs is not None else [a for a in accounts() if os.path.exists(a["path"])]
    if not acs:
        sys.exit("Không có tài khoản Apple nào có key (secret ASC_KEY_P8 / ASC_KEY_P8_2 … _9).")
    for a in acs:
        use(a)
        if find_app(bundle):
            return a
    hint = next((x.get("account", "") for x in kit().get("apps", []) if x.get("bundle_id") == bundle), "")
    if hint:
        for a in acs:
            if a["key_id"] == hint or a["name"] == hint:
                use(a)
                return a
    a = next((x for x in acs if x["main"]), acs[0])
    use(a)
    return a


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "write":
        ok = write_all()
        if not ok:
            sys.exit("Chưa có key nào dùng được. Thêm secret ASC_KEY_P8 (Settings → Secrets and variables → Actions) "
                     "hoặc thêm tài khoản trong exe IPA Uploader.")
        print("Tài khoản Apple:", ", ".join(f"{a['name']} ({a['key_id']})" for a in ok), file=sys.stderr)
    elif cmd == "pick":
        a = pick(sys.argv[2])
        main_a = next((x for x in accounts() if x["main"]), None)
        print(f"ASC_KEY_ID={a['key_id']}\nASC_ISSUER_ID={a['issuer']}\nASC_KEY_PATH={a['path']}\n"
              f"APPLE_TEAM_ID={a['team']}\nACCOUNT_NAME={a['name']}")
        if main_a and os.path.exists(main_a["path"]):
            print(f"MAIN_ASC_KEY_ID={main_a['key_id']}\nMAIN_ASC_ISSUER_ID={main_a['issuer']}\nMAIN_ASC_KEY_PATH={main_a['path']}")
        print(f"Dùng tài khoản: {a['name']} (team {a['team'] or '?'})", file=sys.stderr)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
