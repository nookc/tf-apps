#!/usr/bin/env python3
"""App Store Connect API cho CI của TF Starter Kit.

Ký app bằng chứng chỉ phân phối TẠM: mỗi lần chạy tạo 1 chứng chỉ Apple Distribution + 1 provisioning profile
App Store từ API key, dùng xong lần sau thì thu hồi. Chỉ thu hồi đúng chứng chỉ / profile do CI này tạo
(ghi trong state.json), không đụng chứng chỉ khác của tài khoản.

Lệnh:
  asc.py prune STATE.json             thu hồi chứng chỉ + xóa profile của lần chạy trước (nếu có)
  asc.py prune-ci                     dọn chứng chỉ tạm CI còn sót (profile tên "<X> CI <số>"/"TF Kit <app> <số>")
  asc.py setup DIR                    tạo key, CSR, chứng chỉ, profile vào DIR; in ra biến cho GITHUB_OUTPUT
  asc.py ensure-bundle NAME           đăng ký BUNDLE_ID nếu chưa có
  asc.py find-app                     in id app ứng với BUNDLE_ID (rỗng nếu chưa tạo)
  asc.py next-build                   số build kế tiếp (lớn nhất trên App Store Connect + 1)
  asc.py wait-build VERSION           chờ bản build xử lý xong (VALID)
  asc.py submit-beta GROUP "WHATS_NEW" đưa build mới nhất vào nhóm ngoài GROUP và gửi Beta App Review.
                                      Thoát 0 nếu đã gửi / đã duyệt; thoát 3 nếu Apple trả lỗi (thử lại sau)
  asc.py beta-status GROUP            chỉ xem: thông tin kiểm thử, thông tin duyệt, build, nhóm, lần nộp
                                      (in có / thiếu, không in số điện thoại / email), rồi thử nộp 1 lần và in đủ lỗi
Biến môi trường: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, BUNDLE_ID, APP_ID.
"""
import base64
import json
import re
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt  # PyJWT (cần thêm gói cryptography cho ES256)

API = "https://api.appstoreconnect.apple.com/v1"


def token():
    key_id = os.environ["ASC_KEY_ID"]
    with open(os.environ["ASC_KEY_PATH"]) as f:
        key = f.read()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"},
        key, algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})


def call(method, path, body=None, ok404=False):
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            txt = r.read().decode()
            return json.loads(txt) if txt else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        if ok404 and e.code in (404, 409):
            print(f"  bỏ qua {method} {path}: {e.code}", file=sys.stderr)
            return None
        sys.exit(f"Lỗi API {method} {path}: HTTP {e.code}\n{msg}")


def run(*cmd):
    # stdout của lệnh con đẩy sang stderr để stdout chỉ còn các dòng key=value cho GITHUB_OUTPUT
    subprocess.run(cmd, check=True, stdout=sys.stderr)


def prune(state_path):
    if not os.path.exists(state_path):
        print("Không có chứng chỉ cũ của CI.")
        return
    with open(state_path) as f:
        st = json.load(f)
    if st.get("profileId"):
        call("DELETE", f"/profiles/{st['profileId']}", ok404=True)
        print("Đã xóa profile cũ", st["profileId"])
    if st.get("certId"):
        call("DELETE", f"/certificates/{st['certId']}", ok404=True)
        print("Đã thu hồi chứng chỉ tạm cũ", st["certId"])


CI_PROFILE = re.compile(r"^(TF Kit \S+|[A-Za-z0-9]+ CI) \d{6,}$")


def prune_ci():
    """Thu hồi chứng chỉ tạm do CI tạo mà lần trước chưa dọn (vd chạy ở repo khác).
    Chỉ đụng chứng chỉ gắn với profile tên kiểu "<Tên> CI <số lần chạy>" / "TF Kit <app> <số lần chạy>"
    và KHÔNG được profile nào khác (do người dùng tạo) dùng."""
    r = call("GET", "/profiles?limit=200&include=certificates&fields[profiles]=name,certificates")
    ci_certs, other_certs, ci_profiles = set(), set(), []
    for p in r.get("data", []):
        certs = {c["id"] for c in p.get("relationships", {}).get("certificates", {}).get("data", []) or []}
        if CI_PROFILE.match(p["attributes"].get("name", "")):
            ci_certs |= certs
            ci_profiles.append(p["id"])
        else:
            other_certs |= certs
    for pid in ci_profiles:
        call("DELETE", f"/profiles/{pid}", ok404=True)
    n = 0
    for cid in ci_certs - other_certs:
        call("DELETE", f"/certificates/{cid}", ok404=True)
        n += 1
    print(f"Đã dọn {len(ci_profiles)} profile tạm và {n} chứng chỉ tạm của CI.")


def setup(workdir):
    os.makedirs(workdir, exist_ok=True)
    key = os.path.join(workdir, "dist.key")
    csr = os.path.join(workdir, "dist.csr")
    ossl = "/usr/bin/openssl" if os.path.exists("/usr/bin/openssl") else "openssl"
    run(ossl, "genrsa", "-out", key, "2048")
    run(ossl, "req", "-new", "-key", key, "-out", csr, "-subj", "/CN=TF Starter Kit CI/C=VN")
    with open(csr) as f:
        csr_text = f.read()

    r = call("POST", "/certificates", {"data": {"type": "certificates", "attributes": {
        "certificateType": "DISTRIBUTION", "csrContent": csr_text}}})
    cert_id = r["data"]["id"]
    der = base64.b64decode(r["data"]["attributes"]["certificateContent"])
    with open(os.path.join(workdir, "dist.cer"), "wb") as f:
        f.write(der)
    print("Đã tạo chứng chỉ tạm", cert_id, r["data"]["attributes"].get("name"), file=sys.stderr)

    bundle = os.environ["BUNDLE_ID"]
    q = urllib.parse.urlencode({"filter[identifier]": bundle, "limit": "200"})
    ids = [b for b in call("GET", f"/bundleIds?{q}")["data"] if b["attributes"]["identifier"] == bundle]
    if not ids:
        sys.exit(f"Chưa đăng ký Bundle ID {bundle}")
    bid = ids[0]["id"]

    name = f"{os.environ.get('PROFILE_PREFIX', 'TF Kit CI')} {os.environ.get('GITHUB_RUN_ID', int(time.time()))}"
    r = call("POST", "/profiles", {"data": {
        "type": "profiles",
        "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
        "relationships": {
            "bundleId": {"data": {"type": "bundleIds", "id": bid}},
            "certificates": {"data": [{"type": "certificates", "id": cert_id}]},
        }}})
    prof = r["data"]
    with open(os.path.join(workdir, "dist.mobileprovision"), "wb") as f:
        f.write(base64.b64decode(prof["attributes"]["profileContent"]))
    state = {"certId": cert_id, "profileId": prof["id"], "profileName": name,
             "profileUuid": prof["attributes"]["uuid"]}
    with open(os.path.join(workdir, "state.json"), "w") as f:
        json.dump(state, f)
    print(f"cert_id={cert_id}")
    print(f"profile_id={prof['id']}")
    print(f"profile_name={name}")
    print(f"profile_uuid={prof['attributes']['uuid']}")


def ensure_bundle(name):
    """Đăng ký Bundle ID (BUNDLE_ID) nếu chưa có. Chỉ thêm, không sửa/xóa id khác."""
    bundle = os.environ["BUNDLE_ID"]
    q = urllib.parse.urlencode({"filter[identifier]": bundle, "limit": "200"})
    ids = [b for b in call("GET", f"/bundleIds?{q}")["data"] if b["attributes"]["identifier"] == bundle]
    if ids:
        print(f"Bundle ID {bundle} đã có ({ids[0]['id']})", file=sys.stderr)
        return
    r = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {
        "identifier": bundle, "name": name, "platform": "IOS"}}})
    print(f"Đã đăng ký Bundle ID {bundle} ({r['data']['id']})", file=sys.stderr)


def find_app():
    """In id app trên App Store Connect ứng với BUNDLE_ID (rỗng nếu chưa tạo app)."""
    bundle = os.environ["BUNDLE_ID"]
    q = urllib.parse.urlencode({"filter[bundleId]": bundle, "limit": "5"})
    apps = [a for a in call("GET", f"/apps?{q}").get("data", []) if a["attributes"]["bundleId"] == bundle]
    print(apps[0]["id"] if apps else "")


def latest_version():
    """In số phiên bản (CFBundleShortVersionString) của build mới nhất đã tải lên app APP_ID (rỗng nếu chưa có)."""
    app = os.environ["APP_ID"]
    q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "1",
                                "include": "preReleaseVersion", "fields[preReleaseVersions]": "version"})
    r = call("GET", f"/builds?{q}")
    inc = [x for x in r.get("included", []) if x["type"] == "preReleaseVersions"]
    print(inc[0]["attributes"]["version"] if inc else "")


def next_build():
    app = os.environ["APP_ID"]
    q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "20", "fields[builds]": "version"})
    best = 0
    for b in call("GET", f"/builds?{q}").get("data", []):
        try:
            best = max(best, int(b["attributes"]["version"]))
        except (ValueError, KeyError, TypeError):
            pass
    print(best + 1)


def wait_build(version, minutes=50):
    app = os.environ["APP_ID"]
    q = urllib.parse.urlencode({"filter[app]": app, "filter[version]": version,
                                "fields[builds]": "version,processingState,expired"})
    deadline = time.time() + minutes * 60
    last = None
    while time.time() < deadline:
        data = call("GET", f"/builds?{q}").get("data", [])
        state = data[0]["attributes"]["processingState"] if data else "CHƯA THẤY"
        if state != last:
            print(time.strftime("%H:%M:%S"), "build", version, state, flush=True)
            last = state
        if state == "VALID":
            print(data[0]["id"])
            return
        if state in ("FAILED", "INVALID"):
            sys.exit(f"Build {version} xử lý lỗi: {state}")
        time.sleep(30)
    sys.exit("Hết thời gian chờ App Store Connect xử lý build")


def call_raw(method, path, body=None):
    """Như call() nhưng trả về (mã HTTP, JSON) thay vì dừng chương trình khi lỗi."""
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            txt = r.read().decode()
            return r.status, (json.loads(txt) if txt else {})
    except urllib.error.HTTPError as e:
        txt = e.read().decode(errors="replace")
        try:
            return e.code, json.loads(txt)
        except ValueError:
            return e.code, {"raw": txt}


def submit_beta(group_name, whats_new):
    app = os.environ["APP_ID"]
    q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "1",
                                "fields[builds]": "version,processingState,expired"})
    builds = call("GET", f"/builds?{q}").get("data", [])
    if not builds:
        sys.exit("Chưa có build nào")
    b = builds[0]
    bid, ver = b["id"], b["attributes"]["version"]
    print("Build mới nhất:", ver, b["attributes"]["processingState"])
    if b["attributes"]["processingState"] != "VALID" or b["attributes"]["expired"]:
        print("Build chưa sẵn sàng"); sys.exit(3)

    # Nội dung "Cần thử gì" (tiếng Việt)
    locs = call("GET", f"/builds/{bid}/betaBuildLocalizations").get("data", [])
    if not any(l["attributes"]["locale"] == "vi" for l in locs):
        st, r = call_raw("POST", "/betaBuildLocalizations", {"data": {
            "type": "betaBuildLocalizations", "attributes": {"locale": "vi", "whatsNew": whats_new},
            "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
        print("Thêm mô tả cần thử:", st)

    # Nhóm thử nghiệm ngoài + link công khai
    gq = urllib.parse.urlencode({"fields[betaGroups]": "name,isInternalGroup,publicLink,publicLinkEnabled", "limit": "50"})
    groups = [g for g in call("GET", f"/apps/{app}/betaGroups?{gq}").get("data", [])
              if not g["attributes"]["isInternalGroup"] and g["attributes"]["name"] == group_name]
    if not groups:
        sys.exit(f"Không thấy nhóm ngoài {group_name}")
    g = groups[0]
    st, r = call_raw("POST", f"/betaGroups/{g['id']}/relationships/builds",
                     {"data": [{"type": "builds", "id": bid}]})
    print("Đưa build vào nhóm", group_name + ":", st, "" if st < 300 else json.dumps(r)[:300])
    print("Link công khai:", g["attributes"].get("publicLink"))

    # Đã gửi duyệt chưa
    st, r = call_raw("GET", f"/builds/{bid}/betaAppReviewSubmission")
    if st == 200 and r.get("data"):
        print("Đã gửi duyệt trước đó, trạng thái:", r["data"]["attributes"].get("betaReviewState"))
        return
    # Gửi duyệt. Apple hay trả 422 ENTITY_UNPROCESSABLE "try again later" ngay sau khi build vừa VALID
    # (backend chưa sẵn sàng) → thử lại vài lần, và kiểm tra lại phòng khi lần trước thực ra đã vào.
    waits = [30, 45, 60, 90, 120]
    for attempt in range(len(waits) + 1):
        st, r = call_raw("POST", "/betaAppReviewSubmissions", {"data": {
            "type": "betaAppReviewSubmissions",
            "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
        if st < 300:
            print("Đã gửi Beta App Review, trạng thái:", r["data"]["attributes"].get("betaReviewState"))
            return
        errs = r.get("errors", [r])
        codes = [e.get("code") for e in errs]
        # Đã có lần nộp rồi (gửi trùng) → coi như xong.
        s2, r2 = call_raw("GET", f"/builds/{bid}/betaAppReviewSubmission")
        if s2 == 200 and r2.get("data"):
            print("Đã gửi duyệt, trạng thái:", r2["data"]["attributes"].get("betaReviewState"))
            return
        retryable = st >= 500 or st == 429 or any(c == "ENTITY_UNPROCESSABLE" for c in codes)
        if retryable and attempt < len(waits):
            w = waits[attempt]
            print(f"Apple trả {st} {codes}; thử lại sau {w}s (lần {attempt + 1}/{len(waits)})…", flush=True)
            time.sleep(w)
            continue
        for e in errs:
            print("Apple trả lỗi:", st, e.get("code"), "|", e.get("title"), "|", e.get("detail"),
                  "| mã lỗi:", e.get("id"), "| nguồn:", json.dumps(e.get("source")), "| meta:", json.dumps(e.get("meta")))
        print("Lúc (UTC):", time.strftime("%Y-%m-%d %H:%M:%S", time.gmtime()), "| build id:", bid)
        sys.exit(3)


def has(v):
    return "có" if v else "THIẾU"


def beta_status(group_name):
    """Chỉ đọc (trừ 1 lần thử nộp ở cuối, giống lịch chạy mỗi giờ): in những gì Apple cần để duyệt build ngoài."""
    app = os.environ["APP_ID"]
    a = call("GET", f"/apps/{app}?fields[apps]=name,bundleId,primaryLocale")["data"]["attributes"]
    print("App:", a.get("name"), "|", a.get("bundleId"), "| ngôn ngữ chính:", a.get("primaryLocale"))

    locs = call("GET", f"/apps/{app}/betaAppLocalizations").get("data", [])
    if not locs:
        print("Thông tin kiểm thử (Test Information): THIẾU")
    for l in locs:
        at = l["attributes"]
        print(f"Thông tin kiểm thử [{at.get('locale')}]: mô tả {has(at.get('description'))}, email góp ý "
              f"{has(at.get('feedbackEmail'))}, link chính sách riêng tư {has(at.get('privacyPolicyUrl'))}, "
              f"link marketing {has(at.get('marketingUrl'))}")

    st, d = call_raw("GET", f"/apps/{app}/betaAppReviewDetail")
    if st == 200 and d.get("data"):
        at = d["data"]["attributes"]
        print("Thông tin duyệt (Beta App Review): tên", has(at.get("contactFirstName")), "| họ", has(at.get("contactLastName")),
              "| điện thoại", has(at.get("contactPhone")), "| email", has(at.get("contactEmail")),
              "| cần tài khoản đăng nhập:", at.get("demoAccountRequired"), "| ghi chú", has(at.get("notes")))
    else:
        print("Thông tin duyệt (Beta App Review):", st, json.dumps(d)[:300])

    st, d = call_raw("GET", f"/apps/{app}/betaLicenseAgreement")
    txt = (d.get("data") or {}).get("attributes", {}).get("agreementText") if st == 200 else None
    print("Thoả thuận giấy phép beta:", st, "có chữ riêng" if txt else "để mặc định của Apple")

    q = urllib.parse.urlencode({"filter[app]": app, "sort": "-uploadedDate", "limit": "3",
                                "fields[builds]": "version,processingState,expired,usesNonExemptEncryption,uploadedDate,expirationDate"})
    builds = call("GET", f"/builds?{q}").get("data", [])
    for b in builds:
        at, bid = b["attributes"], b["id"]
        print(f"Build {at['version']}: {at['processingState']}{' (HẾT HẠN)' if at['expired'] else ''} | mã hoá đặc biệt: "
              f"{at.get('usesNonExemptEncryption')} | tải lên {at.get('uploadedDate')} | hết hạn {at.get('expirationDate')}")
        st, bd = call_raw("GET", f"/builds/{bid}/buildBetaDetail")
        bda = (bd.get("data") or {}).get("attributes", {}) if st == 200 else {}
        print("  trạng thái thử nội bộ / ngoài:", bda.get("internalBuildState"), "/", bda.get("externalBuildState"),
              "| tự báo tester:", bda.get("autoNotifyEnabled"))
        bl = call("GET", f"/builds/{bid}/betaBuildLocalizations").get("data", [])
        print("  Cần thử gì:", ", ".join(f"{x['attributes']['locale']} ({len(x['attributes'].get('whatsNew') or '')} ký tự)"
                                        for x in bl) or "THIẾU")
        st, r = call_raw("GET", f"/builds/{bid}/betaAppReviewSubmission")
        print("  Lần nộp duyệt:", (r.get("data") or {}).get("attributes") if st == 200 and r.get("data") else f"chưa có ({st})")
        st, r = call_raw("GET", f"/builds/{bid}/betaGroups?fields[betaGroups]=name")
        print("  Ở nhóm:", ", ".join(g["attributes"]["name"] for g in r.get("data", [])) if st == 200 else st)

    gq = urllib.parse.urlencode({"fields[betaGroups]": "name,isInternalGroup,publicLink,publicLinkEnabled,publicLinkLimit,"
                                 "publicLinkLimitEnabled,feedbackEnabled", "limit": "50"})
    for g in call("GET", f"/apps/{app}/betaGroups?{gq}").get("data", []):
        at = g["attributes"]
        print(f"Nhóm {at['name']}: {'nội bộ' if at['isInternalGroup'] else 'ngoài'} | link công khai bật: "
              f"{at.get('publicLinkEnabled')} | giới hạn: {at.get('publicLinkLimit') if at.get('publicLinkLimitEnabled') else 'không'}"
              f" | góp ý: {at.get('feedbackEnabled')} | {at.get('publicLink') or ''}")
        st, r = call_raw("GET", f"/betaGroups/{g['id']}/betaTesters?limit=200")
        if st == 200:
            print("  số tester:", len(r.get("data", [])))
    print("--- Thử nộp 1 lần ---")
    submit_beta(group_name, "Bản cẩm nang mới: tra cứu item trận, vật phẩm, nhân vật, cách chơi và công cụ tính đập đồ, "
                            "ghép ngọc, ghép đá. Gửi góp ý nếu thấy thông tin nào chưa đúng.")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "prune-ci":
        prune_ci()
    elif cmd == "prune":
        prune(sys.argv[2])
    elif cmd == "setup":
        setup(sys.argv[2])
    elif cmd == "ensure-bundle":
        ensure_bundle(sys.argv[2])
    elif cmd == "find-app":
        find_app()
    elif cmd == "latest-version":
        latest_version()
    elif cmd == "next-build":
        next_build()
    elif cmd == "wait-build":
        wait_build(sys.argv[2])
    elif cmd == "submit-beta":
        submit_beta(sys.argv[2], sys.argv[3])
    elif cmd == "beta-status":
        beta_status(sys.argv[2])
    else:
        sys.exit(__doc__)
