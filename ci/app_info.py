#!/usr/bin/env python3
"""Điền thông tin App Store Connect còn thiếu cho 1 app (để Apple không chặn gửi duyệt vì thiếu mục):
danh mục, Content Rights, link chính sách (App Privacy), độ tuổi (không có nội dung nhạy cảm), mô tả / từ khoá /
link hỗ trợ / bản quyền của phiên bản, liên hệ + ghi chú cho người duyệt. KHÔNG gửi duyệt App Store.

  app_info.py BUNDLE_ID          (đọc apps/<slug>/appstore.json)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import acct  # noqa: E402
import asc  # noqa: E402
import beta  # noqa: E402

problems = []


def soft(method, path, body=None):
    st, r = asc.call_raw(method, path, body)
    if st >= 300:
        errs = "; ".join(f"{e.get('code')}: {e.get('detail')}" for e in (r or {}).get("errors", [])) or str(r)[:300]
        line = f"{method} {path.split('?')[0]} -> {st} {errs}"
        print("  ! " + line)
        problems.append(line)
        return None
    return r or {}


def main(bundle):
    kit = json.load(open(os.path.join(HERE, "..", "kit.json"), encoding="utf-8"))
    k = next((a for a in kit["apps"] if a["bundle_id"] == bundle), None)
    p = os.path.join(HERE, "..", "apps", k["slug"], "appstore.json") if k else ""
    if not p or not os.path.exists(p):
        print("Không có apps/<slug>/appstore.json cho", bundle, "- bỏ qua điền thông tin App Store.")
        return
    m = json.load(open(p, encoding="utf-8"))
    acct.pick(bundle)
    app = acct.find_app(bundle)
    aid = app["id"]
    loc = m.get("locale", "vi")
    print("== Điền thông tin:", app["attributes"]["name"])

    if m.get("contentRights"):
        r = soft("PATCH", f"/apps/{aid}", {"data": {"type": "apps", "id": aid, "attributes": {"contentRightsDeclaration": m["contentRights"]}}})
        print("  Content Rights:", "OK" if r is not None else "lỗi")

    infos = asc.call("GET", f"/apps/{aid}/appInfos")["data"]
    info = next((i for i in infos if i["attributes"].get("state") in ("PREPARE_FOR_SUBMISSION", "REJECTED", "DEVELOPER_REJECTED")
                 or i["attributes"].get("appStoreState") in ("PREPARE_FOR_SUBMISSION", "REJECTED", "DEVELOPER_REJECTED")), infos[0])
    iid = info["id"]
    rel = {"primaryCategory": {"data": {"type": "appCategories", "id": m["category"]}}}
    if m.get("secondaryCategory"):
        rel["secondaryCategory"] = {"data": {"type": "appCategories", "id": m["secondaryCategory"]}}
    print("  Danh mục:", "OK" if soft("PATCH", f"/appInfos/{iid}", {"data": {"type": "appInfos", "id": iid, "relationships": rel}}) is not None else "lỗi")

    locs = asc.call("GET", f"/appInfos/{iid}/appInfoLocalizations")["data"]
    attrs = {"privacyPolicyUrl": m["privacyUrl"]}
    if m.get("subtitle"):
        attrs["subtitle"] = m["subtitle"]
    l = next((x for x in locs if x["attributes"]["locale"] == loc), None)
    if l:
        r = soft("PATCH", f"/appInfoLocalizations/{l['id']}", {"data": {"type": "appInfoLocalizations", "id": l["id"], "attributes": attrs}})
    else:
        r = soft("POST", "/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": dict(attrs, locale=loc, name=app["attributes"]["name"]),
                 "relationships": {"appInfo": {"data": {"type": "appInfos", "id": iid}}}}})
    print("  Link chính sách + phụ đề:", "OK" if r is not None else "lỗi")

    ar = soft("GET", f"/appInfos/{iid}/ageRatingDeclaration")
    if ar:
        cur = ar["data"]["attributes"]
        enums = ["alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
                 "horrorOrFearThemes", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation", "profanityOrCrudeHumor",
                 "sexualContentGraphicAndNudity", "sexualContentOrNudity", "violenceCartoonOrFantasy", "violenceRealistic",
                 "violenceRealisticProlongedGraphicOrSadistic"]
        bools = ["advertising", "ageAssurance", "datingAndRelationships", "gambling", "healthOrWellnessTopics", "lootBox",
                 "messagingAndChat", "parentalControls", "sharedLocation", "socialMedia", "socialMediaAgeRestricted",
                 "unrestrictedWebAccess", "userGeneratedContent"]
        a = {x: "NONE" for x in enums}
        a.update({x: False for x in bools})
        a = {x: v for x, v in a.items() if x in cur}
        rid = ar["data"]["id"]
        r = soft("PATCH", f"/ageRatingDeclarations/{rid}", {"data": {"type": "ageRatingDeclarations", "id": rid, "attributes": a}})
        print("  Độ tuổi (4+):", "OK" if r is not None else "lỗi")

    vers = asc.call("GET", f"/apps/{aid}/appStoreVersions?filter[platform]=IOS&limit=5")["data"]
    ver = next((v for v in vers if v["attributes"]["appStoreState"] in
                ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")), None)
    if ver:
        vid = ver["id"]
        soft("PATCH", f"/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid, "attributes": {"copyright": m["copyright"]}}})
        vlocs = asc.call("GET", f"/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]
        vattrs = {"description": m["description"], "keywords": m["keywords"], "supportUrl": m["supportUrl"],
                  "promotionalText": m.get("promotionalText", "")}
        vl = next((x for x in vlocs if x["attributes"]["locale"] == loc), None)
        if vl:
            r = soft("PATCH", f"/appStoreVersionLocalizations/{vl['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"], "attributes": vattrs}})
        else:
            r = soft("POST", "/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": dict(vattrs, locale=loc),
                     "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
        print("  Mô tả, từ khoá, link hỗ trợ, bản quyền:", "OK" if r is not None else "lỗi")

        c = beta.copied_contact(kit) or {}
        rattrs = {"notes": m.get("reviewNotes", "")[:3900], "demoAccountRequired": False}
        if c.get("email"):
            rattrs.update(contactFirstName=c["first_name"], contactLastName=c["last_name"], contactPhone=c["phone"], contactEmail=c["email"])
        rd = soft("GET", f"/appStoreVersions/{vid}/appStoreReviewDetail")
        if rd and rd.get("data"):
            r = soft("PATCH", f"/appStoreReviewDetails/{rd['data']['id']}", {"data": {"type": "appStoreReviewDetails", "id": rd["data"]["id"], "attributes": rattrs}})
        else:
            r = soft("POST", "/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": rattrs,
                     "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
        print("  Liên hệ + ghi chú cho người duyệt:", "OK" if r is not None else "lỗi")
    if problems:
        print(f"::warning::{len(problems)} mục chưa điền được (xem dòng ! phía trên)")


if __name__ == "__main__":
    main(sys.argv[1])
