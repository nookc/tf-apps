#!/usr/bin/env python3
"""Thiết lập TestFlight bên ngoài + link công khai, rồi gửi Beta App Review cho build mới nhất.

  beta.py APP_DIR GROUP

Đọc APP_DIR/testflight.json (mô tả bản thử, cần thử gì, ghi chú cho người duyệt, link chính sách)
và kit.json (thông tin liên hệ duyệt). Ghi đủ ngay từ lần đầu để Apple không phải hỏi lại.
Biến môi trường: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, APP_ID.
"""
import json
import os
import sys
import time
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asc  # noqa: E402


def main(app_dir, group):
    kit = json.load(open(os.path.join(HERE, "..", "kit.json"), encoding="utf-8"))
    c = kit["review_contact"]
    app = os.environ["APP_ID"]
    tfp = os.path.join(app_dir, "testflight.json") if app_dir else ""
    if not tfp or not os.path.exists(tfp):
        # App tự nhận (không có mã nguồn/testflight.json): giữ thông tin TestFlight đang có, chỉ đưa build vào nhóm
        return add_to_group(app, group, "Bản cập nhật mới.")
    tf = json.load(open(tfp, encoding="utf-8"))
    src = os.environ.get("CONTACT_FROM_APP") or kit.get("contact_from_app")  # tuỳ chọn: chép liên hệ duyệt từ app khác của cùng tài khoản
    if src:
        st, r = asc.call_raw("GET", f"/betaAppReviewDetails/{src}")
        at = (r or {}).get("data", {}).get("attributes", {}) if st < 300 else {}
        if at.get("contactEmail"):
            c = {"first_name": at["contactFirstName"], "last_name": at["contactLastName"],
                 "phone": at["contactPhone"], "email": at["contactEmail"]}
    loc = tf.get("locale", "vi")

    print("== Thông tin thử nghiệm (Test Information)")
    attrs = {"description": tf["description"], "feedbackEmail": tf.get("feedback_email") or c["email"],
             "privacyPolicyUrl": tf["privacy_url"]}
    if tf.get("marketing_url"):
        attrs["marketingUrl"] = tf["marketing_url"]
    locs = asc.call("GET", f"/apps/{app}/betaAppLocalizations").get("data", [])
    l = next((x for x in locs if x["attributes"]["locale"] == loc), None)
    if l:
        st, r = asc.call_raw("PATCH", f"/betaAppLocalizations/{l['id']}", {"data": {"type": "betaAppLocalizations", "id": l["id"], "attributes": attrs}})
    else:
        st, r = asc.call_raw("POST", "/betaAppLocalizations", {"data": {"type": "betaAppLocalizations", "attributes": dict(attrs, locale=loc),
                             "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})
    print("  mô tả, email góp ý, chính sách:", "OK" if st < 300 else f"LỖI {st} {json.dumps(r)[:300]}")

    st, r = asc.call_raw("PATCH", f"/betaAppReviewDetails/{app}", {"data": {"type": "betaAppReviewDetails", "id": app, "attributes": {
        "contactFirstName": c["first_name"], "contactLastName": c["last_name"], "contactPhone": c["phone"],
        "contactEmail": c["email"], "demoAccountRequired": bool(tf.get("demo_account")),
        "demoAccountName": (tf.get("demo_account") or {}).get("user"), "demoAccountPassword": (tf.get("demo_account") or {}).get("password"),
        "notes": tf["review_notes"][:3900]}}})
    print("  liên hệ + ghi chú cho người duyệt:", "OK" if st < 300 else f"LỖI {st} {json.dumps(r)[:300]}")

    add_to_group(app, group, tf.get("what_to_test", "Bản thử mới."))


def add_to_group(app, group, what):
    ext = [g for g in asc.call("GET", f"/apps/{app}/betaGroups?limit=50").get("data", []) if not g["attributes"]["isInternalGroup"]]
    # Dán link TestFlight (https://testflight.apple.com/join/XXXX) -> đưa build vào đúng nhóm có link đó
    link = (os.environ.get("TF_LINK") or "").strip().rstrip("/")
    if link:
        code = link.split("/")[-1]
        hit = [g for g in ext if (g["attributes"].get("publicLink") or "").rstrip("/").split("/")[-1] == code]
        if hit:
            group = hit[0]["attributes"]["name"]
            print("  link", link, "là của nhóm:", group)
        else:
            print(f"::warning::Link {link} không thuộc nhóm nào của app này, dùng nhóm '{group}'.")
    print("== Nhóm thử nghiệm ngoài:", group)
    # Ưu tiên nhóm đúng tên; không có thì dùng nhóm ngoài đang bật link công khai
    pub = [g for g in ext if g["attributes"].get("publicLinkEnabled")]
    if not any(g["attributes"]["name"] == group for g in ext) and pub:
        group = pub[0]["attributes"]["name"]
        print("  dùng nhóm có sẵn:", group)
    gs = [g for g in asc.call("GET", f"/apps/{app}/betaGroups?limit=50").get("data", [])
          if not g["attributes"]["isInternalGroup"] and g["attributes"]["name"] == group]
    if gs:
        gid = gs[0]["id"]
    else:
        gid = asc.call("POST", "/betaGroups", {"data": {"type": "betaGroups", "attributes": {"name": group},
                       "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]["id"]
        print("  đã tạo nhóm")
    st, r = asc.call_raw("PATCH", f"/betaGroups/{gid}", {"data": {"type": "betaGroups", "id": gid, "attributes": {
        "publicLinkEnabled": True, "publicLinkLimitEnabled": False, "feedbackEnabled": True}}})
    print("  bật link công khai:", "OK" if st < 300 else f"LỖI {st} {json.dumps(r)[:300]}")

    want = (os.environ.get("BUILD_NO") or "").strip()
    print("== Chờ Apple xử lý build", want or "mới nhất", "(thường 5–20 phút)")
    for _ in range(60):
        q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "5"})
        bs = asc.call("GET", f"/builds?{q}").get("data", [])
        b = next((x for x in bs if x["attributes"]["version"] == want), None) if want else (bs[0] if bs else None)
        if b and b["attributes"]["processingState"] == "VALID":
            print("  build", b["attributes"]["version"], "đã xử lý xong")
            break
        if b and b["attributes"]["processingState"] in ("FAILED", "INVALID"):
            sys.exit("Apple báo build lỗi khi xử lý: " + b["attributes"]["processingState"])
        time.sleep(60)
    else:
        sys.exit(f"Quá 60 phút build {want} chưa xử lý xong; chạy lại sau.")
    try:
        asc.submit_beta(group, what)
    finally:
        g = asc.call("GET", f"/betaGroups/{gid}")["data"]["attributes"]
        print("\nLINK TESTFLIGHT CÔNG KHAI:", g.get("publicLink"))
        out = os.environ.get("GITHUB_STEP_SUMMARY")
        if out and g.get("publicLink"):
            with open(out, "a") as f:
                f.write(f"### Link TestFlight công khai\n{g['publicLink']}\n\n"
                        "Lần đầu của mỗi phiên bản phải chờ Apple duyệt TestFlight (vài giờ – 1 ngày). "
                        "Các build sau cùng phiên bản thường có ngay.\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
