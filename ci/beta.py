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
    c = copied_contact(kit) or c
    if not tfp or not os.path.exists(tfp):
        # App tự nhận (không có mã nguồn/testflight.json): giữ thông tin TestFlight đang có, chỉ đưa build vào nhóm.
        # App ở tài khoản mới chưa có liên hệ duyệt thì điền liên hệ chép được (Apple bắt buộc).
        st, r = asc.call_raw("GET", f"/betaAppReviewDetails/{app}")
        at = (r or {}).get("data", {}).get("attributes", {}) if st < 300 else {}
        if not at.get("contactEmail") and c.get("email"):
            st, r = asc.call_raw("PATCH", f"/betaAppReviewDetails/{app}", {"data": {"type": "betaAppReviewDetails", "id": app, "attributes": {
                "contactFirstName": c["first_name"], "contactLastName": c["last_name"], "contactPhone": c["phone"], "contactEmail": c["email"]}}})
            print("  điền liên hệ duyệt (app chưa có):", "OK" if st < 300 else f"LỖI {st}")
        locs = asc.call("GET", f"/apps/{app}/betaAppLocalizations").get("data", [])
        if not any((x["attributes"].get("description") or "").strip() for x in locs):
            print("::warning::App này chưa có Test Information (mô tả bản thử, email góp ý, chính sách). Điền 1 lần trong "
                  "App Store Connect → TestFlight → Test Information, nếu không Apple sẽ không nhận gửi duyệt.")
        return add_to_group(app, group, "Bản cập nhật mới.")
    tf = json.load(open(tfp, encoding="utf-8"))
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


def copied_contact(kit):
    """Liên hệ duyệt chép từ app contact_from_app (thử tài khoản đang dùng, rồi tài khoản chính). Không in ra log."""
    src = os.environ.get("CONTACT_FROM_APP") or kit.get("contact_from_app")
    if not src:
        return None
    tries = [None]
    if os.environ.get("MAIN_ASC_KEY_ID") and os.environ["MAIN_ASC_KEY_ID"] != os.environ.get("ASC_KEY_ID"):
        tries.append(("MAIN_ASC_KEY_ID", "MAIN_ASC_ISSUER_ID", "MAIN_ASC_KEY_PATH"))
    cur = {k: os.environ.get(k) for k in ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_KEY_PATH")}
    try:
        for t in tries:
            if t:
                os.environ.update(ASC_KEY_ID=os.environ[t[0]], ASC_ISSUER_ID=os.environ[t[1]], ASC_KEY_PATH=os.environ[t[2]])
            st, r = asc.call_raw("GET", f"/betaAppReviewDetails/{src}")
            at = (r or {}).get("data", {}).get("attributes", {}) if st < 300 else {}
            if at.get("contactEmail"):
                return {"first_name": at["contactFirstName"], "last_name": at["contactLastName"],
                        "phone": at["contactPhone"], "email": at["contactEmail"]}
    finally:
        os.environ.update({k: v for k, v in cur.items() if v})
    return None


def set_export_compliance(b):
    """Khai mã hoá cho build vừa tải lên.

    Thiếu khai thì Apple không cho đưa build cho người thử bên ngoài:
    "Build is not in an externally assignable state" / MISSING_EXPORT_COMPLIANCE.
    IPA ký lại đã có sẵn ITSAppUsesNonExemptEncryption=false trong Info.plist; hàm này lo
    các build cũ (tải lên trước khi có khai) để khỏi phải vào App Store Connect bấm tay.
    """
    if (b["attributes"].get("usesNonExemptEncryption")) is not None:
        return  # đã khai rồi (dù true hay false)
    st, r = asc.call_raw("PATCH", f"/builds/{b['id']}", {"data": {
        "type": "builds", "id": b["id"], "attributes": {"usesNonExemptEncryption": False}}})
    if st < 300:
        print("  khai mã hoá: OK (app chỉ dùng mã hoá chuẩn của iOS)")
    else:
        print(f"::warning::Không khai được mã hoá qua API ({st}). Vào App Store Connect → TestFlight → "
              f"build này → trả lời câu hỏi mã hoá, rồi chạy lại 'Gửi duyệt lại TestFlight'.")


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
    # Chờ tối đa WAIT_MINUTES phút. Phải THẤP HƠN timeout-minutes của job, nếu không job bị
    # GitHub cắt giữa vòng chờ: log mất sạch và build không kịp được đưa vào nhóm.
    wait_min = int(os.environ.get("WAIT_MINUTES") or 25)
    print(f"== Chờ Apple xử lý build {want or 'mới nhất'} (thường 5–20 phút, tối đa {wait_min} phút)")
    sys.stdout.flush()
    done = False
    for i in range(wait_min):
        q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "5"})
        bs = asc.call("GET", f"/builds?{q}").get("data", [])
        b = next((x for x in bs if x["attributes"]["version"] == want), None) if want else (bs[0] if bs else None)
        state = b["attributes"]["processingState"] if b else "chưa thấy build"
        if b and state == "VALID":
            print(f"  [{i + 1}/{wait_min}] build {b['attributes']['version']} đã xử lý xong")
            set_export_compliance(b)
            done = True
            break
        if b and state in ("FAILED", "INVALID"):
            sys.exit("Apple báo build lỗi khi xử lý: " + state)
        # In mỗi phút để log luôn có dấu vết, kể cả khi job bị cắt giữa chừng.
        print(f"  [{i + 1}/{wait_min}] {state}, chờ tiếp…")
        sys.stdout.flush()
        time.sleep(60)
    if not done:
        # Build đã nằm trên Apple rồi, chỉ là xử lý chậm: không coi là hỏng.
        print(f"::warning::Quá {wait_min} phút build {want} vẫn chưa xử lý xong. Build đã tải lên Apple, "
              f"chỉ chưa kịp đưa vào nhóm TestFlight. Chạy lại workflow 'Gửi duyệt lại TestFlight' "
              f"sau ít phút để đưa vào nhóm.")
        g = asc.call("GET", f"/betaGroups/{gid}")["data"]["attributes"]
        print("LINK TESTFLIGHT CÔNG KHAI:", g.get("publicLink"))
        return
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
