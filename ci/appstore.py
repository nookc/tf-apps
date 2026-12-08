#!/usr/bin/env python3
"""Chuẩn bị và gửi duyệt App Store cho 1 app có apps/<slug>/appstore.json:
điền thông tin (app_info.py), miễn phí, mọi khu vực (trừ Trung Quốc đại lục), tải ảnh chụp màn hình,
đính kèm video quay màn hình cho người duyệt, gắn build mới nhất, rồi (tuỳ chọn) gửi duyệt.

  appstore.py BUNDLE_ID SHOTS_DIR VIDEO_FILE submit|nosubmit
Cần biến môi trường của prep.sh (key + APP_ID).
"""
import hashlib
import json
import os
import sys
import time
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import app_info  # noqa: E402
import asc  # noqa: E402

problems = app_info.problems
soft = app_info.soft


def step(t):
    print(f"\n== {t}")


def upload_ops(ops, blob):
    for op in ops:
        part = blob[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                     headers={h["name"]: h["value"] for h in op["requestHeaders"]})
        urllib.request.urlopen(req, timeout=300).read()


def main(bundle, shots_dir, video, do_submit):
    app_info.main(bundle)
    app = os.environ["APP_ID"]

    vers = asc.call("GET", f"/apps/{app}/appStoreVersions?filter[platform]=IOS&limit=5")["data"]
    ver = next((v for v in vers if v["attributes"]["appStoreState"] in
                ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")), None)
    if not ver:
        sys.exit("Không có phiên bản App Store nào đang soạn (Prepare for Submission).")
    vid = ver["id"]
    print("Phiên bản App Store:", ver["attributes"]["versionString"], ver["attributes"]["appStoreState"])

    step("Giá: miễn phí")
    pts = soft("GET", f"/apps/{app}/appPricePoints?filter[territory]=USA&limit=200")
    free = next((p for p in (pts or {}).get("data", []) if float(p["attributes"]["customerPrice"]) == 0), None)
    if free:
        r = soft("POST", "/appPriceSchedules", {
            "data": {"type": "appPriceSchedules", "relationships": {
                "app": {"data": {"type": "apps", "id": app}},
                "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
                "manualPrices": {"data": [{"type": "appPrices", "id": "${p0}"}]}}},
            "included": [{"type": "appPrices", "id": "${p0}", "attributes": {"startDate": None},
                          "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]})
        print("  OK" if r is not None else "  lỗi")

    step("Khu vực: mọi nơi trừ Trung Quốc đại lục")
    st, av = asc.call_raw("GET", f"/apps/{app}/appAvailabilityV2")
    if st >= 300 or not (av or {}).get("data"):
        terr, nxt = [], "/territories?limit=200"
        while nxt:
            r = soft("GET", nxt)
            if not r:
                break
            terr += [t["id"] for t in r["data"] if t["id"] != "CHN"]
            nxt = r.get("links", {}).get("next")
            nxt = nxt.replace("https://api.appstoreconnect.apple.com/v1", "") if nxt else None
        r = soft("POST", "https://api.appstoreconnect.apple.com/v2/appAvailabilities", {
            "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
                     "relationships": {"app": {"data": {"type": "apps", "id": app}},
                                       "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": f"${{{t}}}"} for t in terr]}}},
            "included": [{"type": "territoryAvailabilities", "id": f"${{{t}}}", "attributes": {"available": True},
                          "relationships": {"territory": {"data": {"type": "territories", "id": t}}}} for t in terr]})
        print(f"  {len(terr)} khu vực:", "OK" if r is not None else "lỗi")
    else:
        print("  đã có sẵn")

    vlocs = asc.call("GET", f"/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]
    vlid = vlocs[0]["id"] if vlocs else None
    shots = sorted(f for f in os.listdir(shots_dir) if f.endswith(".png"))[:10] if os.path.isdir(shots_dir) else []
    step(f"Ảnh chụp màn hình ({len(shots)})")
    if shots and vlid:
        sets = asc.call("GET", f"/appStoreVersionLocalizations/{vlid}/appScreenshotSets")["data"]
        sset = next((s for s in sets if s["attributes"]["screenshotDisplayType"] in ("APP_IPHONE_67", "APP_IPHONE_69")), None)
        if not sset:
            for dt in ("APP_IPHONE_67", "APP_IPHONE_69"):
                r = soft("POST", "/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": dt},
                         "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vlid}}}}})
                if r:
                    sset = r["data"]
                    break
        if sset:
            for old in asc.call("GET", f"/appScreenshotSets/{sset['id']}/appScreenshots")["data"]:
                soft("DELETE", f"/appScreenshots/{old['id']}")
            for f in shots:
                blob = open(os.path.join(shots_dir, f), "rb").read()
                r = soft("POST", "/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": f, "fileSize": len(blob)},
                         "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": sset["id"]}}}}})
                if not r:
                    continue
                upload_ops(r["data"]["attributes"]["uploadOperations"], blob)
                soft("PATCH", f"/appScreenshots/{r['data']['id']}", {"data": {"type": "appScreenshots", "id": r["data"]["id"],
                     "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()}}})
                print("  đã tải", f)

    step("Video quay màn hình cho người duyệt")
    rd = asc.call("GET", f"/appStoreVersions/{vid}/appStoreReviewDetail").get("data")
    if rd and os.path.isfile(video):
        rid = rd["id"]
        note = ("\n\nAttached: a screen recording of the app (recorded in the iOS Simulator, an automatic walkthrough of every "
                "screen and feature). The app has no login, no network access and no in-app purchases.")
        notes = rd["attributes"].get("notes") or ""
        if "Attached: a screen recording" not in notes:
            soft("PATCH", f"/appStoreReviewDetails/{rid}", {"data": {"type": "appStoreReviewDetails", "id": rid,
                 "attributes": {"notes": (notes + note)[:4000]}}})
        for old in (soft("GET", f"/appStoreReviewDetails/{rid}/appStoreReviewAttachments") or {}).get("data", []):
            soft("DELETE", f"/appStoreReviewAttachments/{old['id']}")
        blob = open(video, "rb").read()
        name = os.path.basename(video)
        r = soft("POST", "/appStoreReviewAttachments", {"data": {"type": "appStoreReviewAttachments",
                 "attributes": {"fileName": name, "fileSize": len(blob)},
                 "relationships": {"appStoreReviewDetail": {"data": {"type": "appStoreReviewDetails", "id": rid}}}}})
        if r:
            upload_ops(r["data"]["attributes"]["uploadOperations"], blob)
            soft("PATCH", f"/appStoreReviewAttachments/{r['data']['id']}", {"data": {"type": "appStoreReviewAttachments",
                 "id": r["data"]["id"], "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()}}})
            print(f"  đã đính kèm {name} ({len(blob) // 1024} KB)")
    else:
        print("  bỏ qua (không có video hoặc chưa có mục duyệt)")

    step("Gắn build")
    q = urllib.parse.urlencode({"filter[app]": app, "filter[processingState]": "VALID", "filter[expired]": "false",
                                "sort": "-uploadedDate", "limit": "1"})
    b = asc.call("GET", f"/builds?{q}")["data"]
    if b:
        r = soft("PATCH", f"/appStoreVersions/{vid}/relationships/build", {"data": {"type": "builds", "id": b[0]["id"]}})
        print("  build", b[0]["attributes"]["version"], "OK" if r is not None else "lỗi")
    else:
        problems.append("Chưa có build dùng được để gắn")

    if do_submit:
        step("Gửi duyệt App Store")
        subs = (soft("GET", f"/apps/{app}/reviewSubmissions?filter[platform]=IOS&filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES&limit=5") or {}).get("data", [])
        sub = subs[0] if subs else (soft("POST", "/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                                         "relationships": {"app": {"data": {"type": "apps", "id": app}}}}}) or {}).get("data")
        if sub:
            items = (soft("GET", f"/reviewSubmissions/{sub['id']}/items") or {}).get("data", [])
            if not items:
                soft("POST", "/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
                     "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                     "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
            r = soft("PATCH", f"/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions", "id": sub["id"],
                     "attributes": {"submitted": True}}})
            if r is not None:
                print("  ĐÃ GỬI DUYỆT App Store:", r["data"]["attributes"].get("state"))
    if problems:
        print(f"\n::warning::{len(problems)} mục lỗi:")
        for p in problems:
            print("  - " + p)
        if do_submit:
            sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], len(sys.argv) > 4 and sys.argv[4] == "submit")
