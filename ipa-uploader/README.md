# IPA Uploader (Windows)

Mở exe → lần đầu nhập **repo của kit** (vd `ten-github/tf-kit`) + **GitHub token** → kéo file `.ipa` thả vào →
exe đưa lên GitHub Release → workflow **Upload IPA** ký lại, tăng số build, giữ phiên bản, tải lên TestFlight → báo kết quả.

- Danh sách app lấy từ `kit.json` trong repo (thêm app vào kit.json là exe tự biết, không cần build lại exe).
- Bảng "Đang có trên TestFlight" + link công khai lấy từ nhánh `tf-status` (workflow tự ghi).
- Exe chặn trước: Bundle ID không có trong kit.json, IPA là app khác (tên file thực thi không khớp `executable`),
  IPA build bằng SDK cũ hơn iOS 26. Cảnh báo: iOS tối thiểu < 13 (tự nâng lên 13).

Token GitHub (fine-grained): chỉ chọn repo của kit; quyền **Contents**, **Actions**, **Secrets**: Read and write
(Secrets chỉ cần khi thêm tài khoản Apple).

- **Nhóm TestFlight**: bấm ô để xem mọi nhóm + link của app, gõ tên để tìm, dán link, hoặc **+ Tạo link mới**
  (workflow `tf-group.yml`).
- **Tài khoản Apple** (dưới cùng): thêm tài khoản bằng file `.p8` + Issuer ID. Exe kiểm tra key với Apple, lưu key mã hoá
  vào secret `ASC_KEY_P8_2` … `_9`, ghi vào `kit.json`. Thả IPA là workflow tự dùng tài khoản có app đó.
- `internal/xcrypto`: bản sao rút gọn của golang.org/x/crypto (nacl box, giấy phép BSD trong LICENSE) để mã hoá secret
  theo cách GitHub yêu cầu, không cần tải thư viện ngoài.
Lưu ở `%APPDATA%\ipa-uploader\` trên máy dùng exe.

## Các file
| File | Làm gì |
|---|---|
| `main.go` | Khởi động, token/repo lưu ở %APPDATA%, đọc kit.json, gọi GitHub API (`gh`), mở link |
| `gui.go` | Máy chủ cục bộ + cửa sổ Edge `--app`; các API: state/token/inspect/start/job/status/newgroup; tự tắt khi đóng cửa sổ |
| `ui.html` | Toàn bộ giao diện (nhúng vào exe): kéo thả IPA, bảng TestFlight, chọn/tìm/tạo nhóm, tài khoản Apple |
| `plist.go` | Đọc Info.plist (binary + XML) trong IPA: Bundle ID, phiên bản, build, SDK, iOS tối thiểu |
| `accounts.go` | Tài khoản Apple: kiểm tra key với Apple (JWT ES256), lưu secret ASC_KEY_P8_2…9 (mã hoá sealed box), sửa kit.json |
| `keywizard.go` | Trợ giúp thêm tài khoản: tìm AuthKey_*.p8 vừa tải trong Downloads, đọc Issuer ID từ clipboard |
| `console_*.go`, `hide_*.go` | Ẩn cửa sổ console / lệnh PowerShell trên Windows |
| `internal/xcrypto/` | Bản sao rút gọn golang.org/x/crypto (nacl box, BSD license) để mã hoá secret GitHub, không cần tải thư viện |

## Build lại exe
Cần Go 1.24+ (https://go.dev/dl). Không cần tải thêm thư viện nào. Trong thư mục này:

    Windows PowerShell:  $env:GOOS="windows"; $env:GOARCH="amd64"; $env:CGO_ENABLED="0"
                         go build -trimpath -ldflags "-s -w -H windowsgui" -o IPA-Uploader.exe .
    Mac/Linux:           GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -H windowsgui" -o IPA-Uploader.exe .

Điền sẵn repo lần đầu: thêm `-X main.defaultRepo=nookc/tf-apps` vào trong `-ldflags "…"`.

Bỏ `-H windowsgui` để thấy cửa sổ console báo lỗi khi sửa code. Sửa giao diện chỉ cần sửa `ui.html` rồi build lại.
