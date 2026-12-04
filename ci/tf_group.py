#!/usr/bin/env python3
"""Tạo nhóm thử nghiệm ngoài có link TestFlight công khai cho một app (hoặc bật link cho nhóm đã có tên đó).
Nhóm mới được gắn sẵn build mới nhất đã qua duyệt TestFlight, để link mở ra là cài được ngay.

  tf_group.py BUNDLE_ID "Tên nhóm"
"""
import json
import os
import sys
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asc  # noqa: E402


def main(bundle, name):
    name = " ".join(name.split())
    if not name or len(name) > 50:
        sys.exit("Tên nhóm phải có 1–50 ký tự.")
    kit = json.load(open(os.path.join(HERE, "..", "kit.json"), encoding="utf-8"))
    q = urllib.parse.urlencode({"filter[bundleId]": bundle, "fields[apps]": "name,bundleId"})
    apps = [a for a in asc.call("GET", f"/apps?{q}").get("data", []) if a["attributes"]["bundleId"] == bundle]
    if not apps:
        sys.exit(f"Không có app nào với Bundle ID {bundle} trên App Store Connect.")
    app = apps[0]["id"]
    if app in kit.get("exclude_app_ids", []):
        sys.exit(f"App {app} nằm trong exclude_app_ids của kit.json.")
    print("App:", apps[0]["attributes"]["name"], bundle, app)

    ext = [g for g in asc.call("GET", f"/apps/{app}/betaGroups?limit=200").get("data", [])
           if not g["attributes"]["isInternalGroup"]]
    hit = [g for g in ext if g["attributes"]["name"].lower() == name.lower()]
    if hit:
        gid = hit[0]["id"]
        print("Nhóm đã có:", hit[0]["attributes"]["name"])
    else:
        gid = asc.call("POST", "/betaGroups", {"data": {"type": "betaGroups", "attributes": {"name": name},
                       "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]["id"]
        print("Đã tạo nhóm:", name)
    st, r = asc.call_raw("PATCH", f"/betaGroups/{gid}", {"data": {"type": "betaGroups", "id": gid, "attributes": {
        "publicLinkEnabled": True, "publicLinkLimitEnabled": False, "feedbackEnabled": True}}})
    if st >= 300:
        sys.exit(f"Không bật được link công khai: {st} {json.dumps(r)[:300]}")

    # Gắn build mới nhất đã được duyệt TestFlight (không cần duyệt lại)
    q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "20", "include": "buildBetaDetail"})
    r = asc.call("GET", f"/builds?{q}")
    det = {x["id"]: x["attributes"] for x in r.get("included", []) if x["type"] == "buildBetaDetails"}
    for b in r.get("data", []):
        d = det.get(((b.get("relationships", {}).get("buildBetaDetail") or {}).get("data") or {}).get("id"), {})
        if b["attributes"].get("expired") or d.get("externalBuildState") not in ("BETA_APPROVED", "IN_BETA_TESTING"):
            continue
        st, r2 = asc.call_raw("POST", f"/betaGroups/{gid}/relationships/builds", {"data": [{"type": "builds", "id": b["id"]}]})
        print("Gắn build", b["attributes"]["version"] + ":", "OK" if st < 300 else f"LỖI {st} {json.dumps(r2)[:300]}")
        break
    else:
        print("Chưa có build nào đã duyệt TestFlight; link sẽ có bản cài sau lần tải lên tới.")

    g = asc.call("GET", f"/betaGroups/{gid}")["data"]["attributes"]
    print("\nLINK TESTFLIGHT MỚI:", g.get("publicLink"))
    out = os.environ.get("GITHUB_STEP_SUMMARY")
    if out and g.get("publicLink"):
        with open(out, "a") as f:
            f.write(f"### Nhóm {g['name']}\n{g['publicLink']}\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
