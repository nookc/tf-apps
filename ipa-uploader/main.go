// IPA Uploader (TF Starter Kit): kéo file .ipa thả vào exe -> đưa lên GitHub Release của repo kit
// -> workflow "Upload IPA" tự ký lại, tự tăng số build, tải lên TestFlight -> báo kết quả.
//
// Token GitHub chỉ lưu trên máy này (thư mục cấu hình của người dùng), không nằm trong exe.
package main

import (
	"archive/zip"
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"time"
)

const workflow = "upload-ipa.yml"

type appInfo struct{ Name, Short, TestFlight, Exe string }

// repo GitHub (owner/ten-repo) và danh sách app: đọc từ kit.json trong repo, không viết cứng trong exe.
var (
	repo   string
	apps   = map[string]appInfo{}
	kitErr string
)

func cfgDir() string {
	d, err := os.UserConfigDir()
	if err != nil {
		d = "."
	}
	return filepath.Join(d, "ipa-uploader")
}

func repoPath() string { return filepath.Join(cfgDir(), "repo.txt") }

// defaultRepo: repo điền sẵn lần đầu (đặt khi build: -ldflags "-X main.defaultRepo=ten/repo").
var defaultRepo = ""

func loadRepo() string {
	b, err := os.ReadFile(repoPath())
	if err != nil {
		return defaultRepo
	}
	return strings.TrimSpace(string(b))
}

// loadKit đọc kit.json (nhánh mặc định) của repo để biết các app được nhận.
func loadKit(token string) error {
	var c struct {
		Content string `json:"content"`
	}
	if err := gh(token, "GET", "https://api.github.com/repos/"+repo+"/contents/kit.json", nil, &c); err != nil {
		if strings.Contains(err.Error(), "404") {
			return fmt.Errorf("repo %s chưa có file kit.json ở nhánh chính. Đẩy bộ TF Starter Kit lên repo này trước", repo)
		}
		return fmt.Errorf("không đọc được kit.json trong repo %s: %v", repo, err)
	}
	raw, err := base64.StdEncoding.DecodeString(strings.ReplaceAll(c.Content, "\n", ""))
	if err != nil {
		return err
	}
	var k struct {
		Apps []struct {
			Slug       string `json:"slug"`
			Name       string `json:"name"`
			BundleID   string `json:"bundle_id"`
			Scheme     string `json:"scheme"`
			Executable string `json:"executable"`
		} `json:"apps"`
	}
	if err := json.Unmarshal(raw, &k); err != nil {
		return fmt.Errorf("kit.json sai cú pháp: %v", err)
	}
	parseAccounts(raw)
	m := map[string]appInfo{}
	for _, a := range k.Apps {
		exe := a.Executable
		if exe == "" {
			exe = a.Scheme
		}
		old := apps[a.BundleID]
		m[a.BundleID] = appInfo{Name: a.Name, Short: a.Slug, Exe: exe, TestFlight: old.TestFlight}
	}
	apps = m
	return nil
}

func appNames() string {
	n := []string{}
	for _, a := range apps {
		n = append(n, a.Name)
	}
	return strings.Join(n, ", ")
}

// ---------- token ----------
func tokenPath() string { return filepath.Join(cfgDir(), "github-token.txt") }

// ---------- GitHub ----------
func gh(token, method, u string, body any, out any) error {
	var rd io.Reader
	if body != nil {
		b, _ := json.Marshal(body)
		rd = bytes.NewReader(b)
	}
	req, _ := http.NewRequest(method, u, rd)
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Accept", "application/vnd.github+json")
	req.Header.Set("X-GitHub-Api-Version", "2022-11-28")
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	b, _ := io.ReadAll(resp.Body)
	if resp.StatusCode >= 300 {
		msg := string(b)
		if len(msg) > 300 {
			msg = msg[:300]
		}
		return fmt.Errorf("GitHub %s → HTTP %d: %s", method, resp.StatusCode, msg)
	}
	if out != nil && len(b) > 0 {
		return json.Unmarshal(b, out)
	}
	return nil
}

type progress struct {
	r     io.Reader
	done  int64
	total int64
	cb    func(done, total int64)
}

func (p *progress) Read(b []byte) (int, error) {
	n, err := p.r.Read(b)
	p.done += int64(n)
	if p.cb != nil {
		p.cb(p.done, p.total)
	}
	return n, err
}

func uploadAsset(token, u string, data []byte, cb func(done, total int64)) error {
	pr := &progress{r: bytes.NewReader(data), total: int64(len(data)), cb: cb}
	req, _ := http.NewRequest("POST", u, pr)
	req.ContentLength = int64(len(data))
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Accept", "application/vnd.github+json")
	req.Header.Set("Content-Type", "application/octet-stream")
	client := &http.Client{Timeout: 60 * time.Minute}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		b, _ := io.ReadAll(resp.Body)
		return fmt.Errorf("HTTP %d: %s", resp.StatusCode, string(b))
	}
	return nil
}

func openURL(u string) {
	switch runtime.GOOS {
	case "windows":
		_ = exec.Command("rundll32", "url.dll,FileProtocolHandler", u).Start()
	case "darwin":
		_ = exec.Command("open", u).Start()
	default:
		_ = exec.Command("xdg-open", u).Start()
	}
}

// ---------- IPA / Info.plist ----------
var infoRe = regexp.MustCompile(`^Payload/[^/]+\.app/Info\.plist$`)

func readIPA(data []byte) (bid, ver, build string, err error) {
	bid, ver, build, _, err = readIPAFull(data)
	return
}

func readIPAFull(data []byte) (bid, ver, build, disp string, err error) {
	m, err := readInfo(data)
	if err != nil {
		return "", "", "", "", err
	}
	d := m["CFBundleDisplayName"]
	if d == "" {
		d = m["CFBundleName"]
	}
	return m["CFBundleIdentifier"], m["CFBundleShortVersionString"], m["CFBundleVersion"], d, nil
}

func readInfo(data []byte) (map[string]string, error) {
	z, err := zip.NewReader(bytes.NewReader(data), int64(len(data)))
	if err != nil {
		return nil, fmt.Errorf("file không phải IPA hợp lệ (không mở được zip): %v", err)
	}
	for _, f := range z.File {
		if !infoRe.MatchString(f.Name) {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			return nil, err
		}
		b, _ := io.ReadAll(rc)
		rc.Close()
		m, err := parsePlist(b)
		if err != nil {
			return nil, fmt.Errorf("không đọc được Info.plist: %v", err)
		}
		return m, nil
	}
	return nil, fmt.Errorf("file không phải IPA hợp lệ (không thấy Payload/*.app/Info.plist)")
}
