# tf-apps — app iPhone đơn giản + tự build, tự đưa lên TestFlight

Repo **public** (để GitHub cho chạy máy Mac miễn phí, không giới hạn phút). Khoá Apple nằm trong GitHub Secret
`ASC_KEY_P8`, không ai đọc được. Không có số điện thoại/email trong repo: liên hệ duyệt TestFlight được chép từ app
`contact_from_app` trong `kit.json`.

| App | Thư mục | TestFlight |
|---|---|---|
| Chia Tiền Nhóm | `apps/chiatien` | https://testflight.apple.com/join/u4C7tVwQ |
| Ghi Điểm | `apps/ghidiem` | https://testflight.apple.com/join/9bk6TrSy |
| Đếm Ngày | `apps/demngay` | https://testflight.apple.com/join/MPyjjH99 |

**Tự nhận app (`auto_apps`)**: mọi app có trên App Store Connect của tài khoản đều dùng được với **Upload IPA** và exe,
không cần thêm vào `kit.json` (trừ app trong `exclude_app_ids`). IPA phải mang đúng Bundle ID của app đó —
workflow không đổi Bundle ID.

- Cập nhật từ mã nguồn: **Actions → Build & TestFlight → Run** (gõ slug, để trống version/build).
- Cập nhật từ file IPA (Xcode 26): exe `ipa-uploader` (repo: `nookc/tf-apps`) hoặc Release kèm `.ipa`.
- Bảng trạng thái: **Actions → TF Status → Run** (tự chạy mỗi ngày).

---


## Kit làm gì cho bạn

| Việc | Ai làm |
|---|---|
| Viết code app (SwiftUI) | AI, theo mẫu `apps/demngay` |
| Build bằng Xcode 26 (Apple bắt buộc SDK iOS 26) | GitHub Actions (máy Mac có sẵn) |
| Tạo chứng chỉ + provisioning profile | Workflow tự tạo, dùng xong tự thu hồi |
| Đăng ký Bundle ID | Workflow tự làm |
| Tăng số build, giữ số phiên bản | Workflow tự làm |
| Điền thông tin TestFlight + ghi chú cho người duyệt (đủ ngay lần đầu) | Workflow, từ `testflight.json` |
| Tạo nhóm thử nghiệm + bật **link công khai** + gửi duyệt | Workflow tự làm |
| Cập nhật bản mới: kéo thả file IPA | exe **IPA Uploader** (Windows) hoặc GitHub Release |
| Tạo tài khoản, khoá API, tạo app trên App Store Connect, bấm chạy | **Bạn** (khoảng 20 phút, làm 1 lần) |

**Chỉ TestFlight, không gửi App Store.** Lý do: mỗi lần App Store duyệt một phiên bản, phiên bản đó bị khoá với
TestFlight và bạn phải lên số mới rồi chờ duyệt lại. Chỉ dùng TestFlight thì mỗi phiên bản chỉ duyệt **1 lần**,
các lần cập nhật sau (cùng phiên bản, build tăng dần) gần như có ngay.

---

## Chuẩn bị (làm 1 lần)

### 1. Tài khoản
- **Apple Developer Program** (99 USD/năm): https://developer.apple.com/programs/
- **GitHub** (miễn phí): https://github.com

### 2. Lấy 3 thông tin Apple
1. **Team ID** (10 ký tự): https://developer.apple.com/account → Membership details.
2. **Khoá API App Store Connect**: https://appstoreconnect.apple.com → **Users and Access** → **Integrations** →
   **App Store Connect API** → **Team Keys** → **+** → tên `TF Kit`, quyền **Admin** → Generate.
   - Ghi lại **Key ID** và **Issuer ID** (hiện ở trên bảng).
   - Bấm **Download** để tải file `AuthKey_XXXX.p8`. **Apple chỉ cho tải 1 lần**, cất kỹ, không gửi cho ai.

### 3. Tạo repo GitHub cho kit
1. GitHub → **New repository** → tên vd `tf-kit` → chọn **Private** (vì `kit.json` có số điện thoại/email) → Create.
2. Tải toàn bộ thư mục kit này lên repo (nút **uploading an existing file**, kéo cả thư mục vào; hoặc dùng git).
   Nhớ có cả thư mục ẩn `.github`.
3. Repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:
   tên `ASC_KEY_P8`, giá trị = mở file `.p8` bằng Notepad, chép **toàn bộ** dán vào.
4. Repo → **Settings** → **Actions** → **General** → **Workflow permissions** → chọn **Read and write permissions** → Save.

### 4. Điền `kit.json`
```json
{
  "team_id": "Team ID của bạn",
  "asc_key_id": "Key ID",
  "asc_issuer_id": "Issuer ID",
  "review_contact": { "first_name": "...", "last_name": "...", "email": "...", "phone": "+84 ..." },
  "apps": [ { "slug": "demngay", "name": "Đếm Ngày", "bundle_id": "com.tenban.demngay",
              "scheme": "DemNgay", "executable": "DemNgay", "group": "Công khai" } ]
}
```
- `review_contact`: thông tin thật để Apple liên hệ khi duyệt bản thử (không công khai).
- `bundle_id`: dạng `com.<tên-bạn>.<tên-app>`, chỉ chữ thường không dấu, số, dấu chấm; **không đổi** sau này.
- `name`: tên app trên App Store Connect (≤ 30 ký tự, **phải chưa ai dùng**; trùng thì thêm chữ, vd "Đếm Ngày - Đếm Ngược").

### 5. Trang chính sách quyền riêng tư (Apple bắt buộc cho TestFlight bên ngoài)
1. Tạo repo **Public** tên `tf-privacy`.
2. Với mỗi app, thêm file `<slug>.md` từ mẫu `privacy/mau-chinh-sach.md` (sửa tên app, mô tả).
3. Repo → **Settings** → **Pages** → Source: **Deploy from a branch** → `main` / `(root)` → Save.
4. Link sẽ là `https://<ten-github>.github.io/tf-privacy/<slug>` → điền vào `privacy_url` trong `apps/<slug>/testflight.json`.

---

## Làm một app mới (mỗi app)

1. **Viết app**: nhờ AI tạo thư mục `apps/<slug>/` theo mẫu `apps/demngay` (xem `HUONG-DAN-CHO-AI.md`).
   Thêm app vào `kit.json`. Tải các file mới lên repo.
2. **Chạy lần 1**: repo → tab **Actions** → **Build & TestFlight** → **Run workflow** → gõ slug (vd `demngay`) → Run.
   Lần đầu workflow **đăng ký Bundle ID rồi dừng** và in hướng dẫn tạo app. Đây là bình thường.
3. **Tạo app trên App Store Connect** (Apple không cho tạo bằng API):
   https://appstoreconnect.apple.com → **Apps** → **+** → **New App**:
   iOS · Name = `name` trong kit.json · Primary Language: Vietnamese · Bundle ID: chọn đúng cái vừa đăng ký ·
   SKU = slug · User Access: Full Access → **Create**. (Nếu báo "user access could not be saved" thì bỏ qua, app vẫn được tạo.)
4. **Chạy lần 2**: Actions → **Build & TestFlight** → Run với cùng slug. Khoảng 10–20 phút:
   build → ký → tải lên → điền thông tin TestFlight → tạo nhóm "Công khai" → bật link → gửi duyệt.
   Cuối log (và trang tóm tắt của lần chạy) có **LINK TESTFLIGHT CÔNG KHAI**.
5. **Chờ Apple duyệt bản thử lần đầu** (vài giờ – 1 ngày). Duyệt xong, ai có iPhone cài app **TestFlight** rồi mở link là cài được.

## Cập nhật app

- **Có mã nguồn trong kit**: sửa code → Actions → **Build & TestFlight** → Run, để trống ô *version* và *build*.
- **Có file IPA build sẵn** (bằng Xcode 26): mở **IPA-Uploader.exe** → kéo IPA vào → **Đưa lên TestFlight**.
  Hoặc tạo GitHub Release (tag bất kỳ), đính kèm file `.ipa`, **Publish release**.

Để trống số phiên bản = giữ phiên bản đang có → **không phải chờ duyệt**, 15–40 phút người thử có bản mới.
Gõ số phiên bản mới (vd `1.1`) = lần đầu của phiên bản đó phải chờ Apple duyệt lại.

---

## Để Apple duyệt ngay lần đầu

Kit đã điền sẵn các mục dưới đây từ `testflight.json`, bạn/AI chỉ cần viết nội dung đúng:

1. **Mô tả bản thử** (`description`): app làm gì, cho ai, viết rõ như mô tả trên App Store.
2. **Cần thử gì** (`what_to_test`): liệt kê thao tác chính.
3. **Ghi chú cho người duyệt** (`review_notes`, tiếng Anh) đủ 6 ý Apple hay hỏi:
   mục đích + đối tượng · cách dùng (có cần đăng nhập không) · dịch vụ bên ngoài · khác biệt theo vùng ·
   nội dung bên thứ ba · tài khoản thử (nếu app có đăng nhập thì điền `demo_account`).
4. **Link chính sách quyền riêng tư** hoạt động được.
5. **Liên hệ duyệt** thật (`review_contact` trong kit.json).
6. **App chạy được, không màn hình trống, không nội dung giả "lorem ipsum"**, có dữ liệu mẫu để người duyệt thấy chức năng.
7. **Khai mã hoá**: `ITSAppUsesNonExemptEncryption = false` trong Info.plist (mẫu đã có) → không bị hỏi về export compliance.
8. **Icon 1024×1024 không trong suốt** (thiếu thì workflow tự vẽ bằng `tools/make_icon.py`).

**Video quay màn hình**: duyệt TestFlight thường **không** đòi video. Video chỉ hay bị đòi khi gửi **App Store**
(kit không gửi App Store). Nếu Apple vẫn hỏi, cài app qua TestFlight, dùng *Ghi màn hình* của iPhone quay 30–60 giây
từ lúc mở app, rồi trả lời Apple kèm video. Video phải quay trên **iPhone thật** — không dùng video giả lập để nói là máy thật.

---

## Những điều KHÔNG làm (có thể bị khoá tài khoản Apple)

- **Không đổi Bundle ID của app khác để đưa vào app đã được duyệt** (đánh tráo nội dung). Kit chặn việc này:
  IPA phải có tên file thực thi khớp `executable` trong kit.json.
- **Không dùng nội dung/thương hiệu/game của người khác** (logo, nhân vật, game server lậu…) nếu không có quyền.
- **Không tạo hàng loạt app na ná nhau** chỉ để thử (Apple coi là spam, guideline 4.3).
- **Không để khoá `.p8`, token, mật khẩu trong repo** hay gửi qua chat.

---

## Chi phí GitHub Actions

Repo private: miễn phí ~2.000 phút/tháng (gói Free), nhưng **máy Mac tính gấp 10** → khoảng 200 phút Mac.
Mỗi lần build/tải lên mất 8–15 phút Mac → khoảng **12–25 lần/tháng**. Xem dùng hết bao nhiêu ở
GitHub → Settings → Billing and plans → Usage. Hết thì workflow dừng tới tháng sau (không tự trừ tiền nếu chưa cài thẻ).

## Lỗi thường gặp

| Thông báo | Cách xử lý |
|---|---|
| `Chưa có secret ASC_KEY_P8` | Làm lại bước 3.3 |
| `team_id / asc_key_id / ... điền ...` | Sửa `kit.json` |
| `Chưa có app '...' trên App Store Connect` | Làm bước "Tạo app trên App Store Connect", rồi chạy lại |
| `Build lỗi` + dòng `error:` | Đưa log cho AI sửa code |
| `Invalid deployment target ... iOS 13` | iOS tối thiểu phải ≥ 13 (mẫu dùng 16) |
| `SDK version issue` / `SDK iOS 18` | IPA phải build bằng Xcode 26 (dùng workflow Build & TestFlight thì tự đúng) |
| `IPA là app '...', không phải ...` | File IPA không phải app đó; build lại đúng app |
| `Bundle ID ... không có trong kit.json` | Thêm app vào kit.json (đúng bundle_id) |
| Link TestFlight mở báo "not accepting testers" | Bản thử chưa được duyệt hoặc đã hết hạn 90 ngày; chờ duyệt / tải bản mới |

## Cấu trúc thư mục

```
kit.json                      cấu hình chung + danh sách app
apps/<slug>/                  mỗi app một thư mục (project.yml, Info.plist, testflight.json, mã Swift, icon)
apps/demngay/                 app mẫu đã chạy thật
vi-du/chiatien, vi-du/ghidiem thêm 2 app mẫu (chia tiền, ghi điểm) để tham khảo
.github/workflows/            Build & TestFlight · Upload IPA · TF Status
ci/                           script (App Store Connect API, ký, TestFlight, trạng thái)
tools/make_icon.py            vẽ icon nhanh
privacy/mau-chinh-sach.md     mẫu trang chính sách quyền riêng tư
ipa-uploader/                 exe Windows kéo thả IPA (+ mã nguồn Go)
HUONG-DAN-CHO-AI.md           hướng dẫn cho AI chat
```
