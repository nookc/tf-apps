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

## Build lại exe
Cần Go 1.22+. Trong thư mục này:

    Windows PowerShell:  $env:GOOS="windows"; $env:GOARCH="amd64"; $env:CGO_ENABLED="0"
                         go build -trimpath -ldflags "-s -w -H windowsgui" -o IPA-Uploader.exe .
    Mac/Linux:           GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -H windowsgui" -o IPA-Uploader.exe .

Bỏ `-H windowsgui` để thấy cửa sổ console báo lỗi khi sửa code.
