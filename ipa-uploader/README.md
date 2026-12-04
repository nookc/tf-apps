# IPA Uploader (Windows)

Mở exe → lần đầu nhập **repo của kit** (vd `ten-github/tf-kit`) + **GitHub token** → kéo file `.ipa` thả vào →
exe đưa lên GitHub Release → workflow **Upload IPA** ký lại, tăng số build, giữ phiên bản, tải lên TestFlight → báo kết quả.

- Danh sách app lấy từ `kit.json` trong repo (thêm app vào kit.json là exe tự biết, không cần build lại exe).
- Bảng "Đang có trên TestFlight" + link công khai lấy từ nhánh `tf-status` (workflow tự ghi).
- Exe chặn trước: Bundle ID không có trong kit.json, IPA là app khác (tên file thực thi không khớp `executable`),
  IPA build bằng SDK cũ hơn iOS 26. Cảnh báo: iOS tối thiểu < 13 (tự nâng lên 13).

Token GitHub (fine-grained): chỉ chọn repo của kit; quyền **Contents: Read and write**, **Actions: Read and write**.
Lưu ở `%APPDATA%\ipa-uploader\` trên máy dùng exe.

## Build lại exe
Cần Go 1.22+. Trong thư mục này:

    Windows PowerShell:  $env:GOOS="windows"; $env:GOARCH="amd64"; $env:CGO_ENABLED="0"
                         go build -trimpath -ldflags "-s -w -H windowsgui" -o IPA-Uploader.exe .
    Mac/Linux:           GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -H windowsgui" -o IPA-Uploader.exe .

Bỏ `-H windowsgui` để thấy cửa sổ console báo lỗi khi sửa code.
