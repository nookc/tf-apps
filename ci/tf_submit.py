#!/usr/bin/env python3
"""Gửi duyệt TestFlight (Beta App Review) lại cho build mới nhất của 1 app, không build/tải lên lại.
Dùng khi lần gửi trước bị Apple trả lỗi tạm (vd 422 "try again later").

  tf_submit.py BUNDLE_ID [Tên nhóm]
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import acct  # noqa: E402
import asc  # noqa: E402


def main(bundle, group=""):
    kit = json.load(open(os.path.join(HERE, "..", "kit.json"), encoding="utf-8"))
    a = acct.pick(bundle)
    app = acct.find_app(bundle)
    if not app:
        sys.exit(f"Không có app {bundle} trong các tài khoản Apple của kit.")
    if app["id"] in kit.get("exclude_app_ids", []):
        sys.exit("App này nằm trong exclude_app_ids.")
    os.environ["APP_ID"] = app["id"]
    print("App:", app["attributes"]["name"], bundle, app["id"], "· tài khoản", a["name"])
    what = "Bản thử mới."
    for k in kit["apps"]:
        p = os.path.join(HERE, "..", "apps", k["slug"], "testflight.json")
        if k["bundle_id"] == bundle and os.path.exists(p):
            what = json.load(open(p, encoding="utf-8")).get("what_to_test", what)
            group = group or k.get("group", "")
    ext = [g for g in asc.call("GET", f"/apps/{app['id']}/betaGroups?limit=50").get("data", []) if not g["attributes"]["isInternalGroup"]]
    if not group or not any(g["attributes"]["name"] == group for g in ext):
        pub = [g for g in ext if g["attributes"].get("publicLinkEnabled")] or ext
        if not pub:
            sys.exit("App chưa có nhóm thử nghiệm ngoài nào.")
        group = pub[0]["attributes"]["name"]
    print("Nhóm:", group)
    asc.submit_beta(group, what)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "")
