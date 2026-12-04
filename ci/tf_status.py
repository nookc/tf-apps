#!/usr/bin/env python3
"""Ghi trạng thái TestFlight (build mới nhất + mọi nhóm/link công khai) của mọi app trong kit.json ra JSON.
exe IPA Uploader đọc file này (nhánh tf-status, file status.json).

  tf_status.py OUT.json
"""
import json
import os
import sys
import time
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asc  # noqa: E402

STATE_VI = {
    "PROCESSING": "Apple đang xử lý", "PROCESSING_EXCEPTION": "Lỗi xử lý", "MISSING_EXPORT_COMPLIANCE": "Thiếu khai mã hoá",
    "READY_FOR_BETA_TESTING": "Sẵn sàng", "IN_BETA_TESTING": "Đang cho thử", "EXPIRED": "Hết hạn",
    "READY_FOR_BETA_SUBMISSION": "Chưa gửi duyệt", "IN_EXPORT_COMPLIANCE_REVIEW": "Apple đang xét",
    "WAITING_FOR_BETA_REVIEW": "Chờ Apple duyệt", "IN_BETA_REVIEW": "Apple đang duyệt", "BETA_REJECTED": "Bị từ chối",
    "BETA_APPROVED": "Đã duyệt",
}


def main(out):
    import acct
    kit = json.load(open(os.path.join(HERE, "..", "kit.json"), encoding="utf-8"))
    res = {"updated": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), "apps": {}, "accounts": []}
    excl = set(kit.get("exclude_app_ids", []))
    owner, asc_apps = {}, {}
    acs = [a for a in acct.accounts(kit) if os.path.exists(a["path"])]
    for a in acs:
        acct.use(a)
        st, r = asc.call_raw("GET", "/apps?limit=200&fields[apps]=name,bundleId")
        n = 0
        for x in (r or {}).get("data", []) if st < 300 else []:
            b = x["attributes"]["bundleId"]
            if x["id"] in excl or b in asc_apps:
                continue
            asc_apps[b], owner[b] = x, a
            n += 1
        res["accounts"].append({"name": a["name"], "key_id": a["key_id"], "team": a["team"], "apps": n,
                                "error": "" if st < 300 else f"Apple từ chối key (HTTP {st})"})
    todo = [(a["bundle_id"], a["name"]) for a in kit["apps"]]
    if kit.get("auto_apps"):
        todo += [(b, x["attributes"]["name"]) for b, x in asc_apps.items() if b not in {t[0] for t in todo}]
    for bid, name in todo:
        if bid not in asc_apps:
            res["apps"][bid] = {"name": name, "error": "chưa tạo app trên App Store Connect"}
            continue
        acct.use(owner[bid])
        app = asc_apps[bid]["id"]
        info = {"name": name, "app_id": app, "account": owner[bid]["name"]}
        q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "1",
                                    "include": "preReleaseVersion,buildBetaDetail"})
        st, r = asc.call_raw("GET", f"/builds?{q}")
        if st < 300 and r.get("data"):
            b = r["data"][0]["attributes"]
            inc = {x["type"]: x["attributes"] for x in r.get("included", [])}
            state = inc.get("buildBetaDetails", {}).get("externalBuildState") or b.get("processingState")
            info.update(version=inc.get("preReleaseVersions", {}).get("version", ""), build=b.get("version", ""),
                        uploaded=b.get("uploadedDate", ""), state=state, stateVi=STATE_VI.get(state, state))
        else:
            info["error"] = "chưa có build"
        st, r = asc.call_raw("GET", f"/apps/{app}/betaGroups?limit=200")
        groups = []
        for g in (r or {}).get("data", []):
            a = g["attributes"]
            if a["isInternalGroup"]:
                continue
            on = bool(a.get("publicLinkEnabled") and a.get("publicLink"))
            groups.append({"name": a["name"], "link": a.get("publicLink") or "" if on else "", "on": on})
            if on and "link" not in info:
                info["link"] = a["publicLink"]
        info["groups"] = sorted(groups, key=lambda x: (not x["on"], x["name"].lower()))
        res["apps"][bid] = info
    json.dump(res, open(out, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(json.dumps(res, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main(sys.argv[1])
