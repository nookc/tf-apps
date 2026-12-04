package main

// Trợ giúp thêm tài khoản Apple cho người mới: tự thấy file AuthKey_*.p8 vừa tải về (thư mục Downloads)
// và tự lấy Issuer ID khi người dùng bấm Copy trên trang App Store Connect (đọc clipboard, chỉ nhận chuỗi đúng dạng Issuer ID).

import (
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"strconv"
	"strings"

	"time"
)

var p8NameRe = regexp.MustCompile(`(?i)^AuthKey_([A-Z0-9]{10})(\s*\(\d+\))?\.p8$`)

func downloadDirs() []string {
	h, _ := os.UserHomeDir()
	ds := []string{filepath.Join(h, "Downloads")}
	if od := os.Getenv("OneDrive"); od != "" {
		ds = append(ds, filepath.Join(od, "Downloads"))
	}
	if runtime.GOOS == "windows" {
		// thư mục Downloads đã bị đổi chỗ (vd sang ổ D:)
		out, err := hiddenCmd("powershell", "-NoProfile", "-NonInteractive", "-Command",
			"(New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path").Output()
		if p := strings.TrimSpace(string(out)); err == nil && p != "" {
			ds = append([]string{p}, ds...)
		}
	}
	return ds
}

func hiddenCmd(name string, args ...string) *exec.Cmd {
	c := exec.Command(name, args...)
	if runtime.GOOS == "windows" {
		c.SysProcAttr = hideWindow()
	}
	return c
}

var cachedDirs []string

func handleKeyWizard(mux *http.ServeMux) {
	// Tìm file .p8 mới tải (sửa đổi sau mốc since, tính bằng giây Unix)
	mux.HandleFunc("/api/p8watch", func(w http.ResponseWriter, r *http.Request) {
		since, _ := strconv.ParseInt(r.URL.Query().Get("since"), 10, 64)
		if cachedDirs == nil {
			cachedDirs = downloadDirs()
		}
		var best os.DirEntry
		var bestDir string
		var bestT time.Time
		for _, d := range cachedDirs {
			ents, err := os.ReadDir(d)
			if err != nil {
				continue
			}
			for _, e := range ents {
				if e.IsDir() || !p8NameRe.MatchString(e.Name()) {
					continue
				}
				fi, err := e.Info()
				if err != nil || fi.Size() > 10000 || fi.ModTime().Unix() < since-120 {
					continue
				}
				if fi.ModTime().After(bestT) {
					best, bestDir, bestT = e, d, fi.ModTime()
				}
			}
		}
		if best == nil {
			writeJSON(w, map[string]any{"found": false, "dirs": cachedDirs})
			return
		}
		b, err := os.ReadFile(filepath.Join(bestDir, best.Name()))
		if err != nil || !strings.Contains(string(b), "PRIVATE KEY") {
			writeJSON(w, map[string]any{"found": false})
			return
		}
		m := p8NameRe.FindStringSubmatch(best.Name())
		writeJSON(w, map[string]any{"found": true, "name": best.Name(), "dir": bestDir,
			"keyId": strings.ToUpper(m[1]), "p8": string(b)})
	})
	// Issuer ID trong clipboard (chỉ trả về nếu đúng dạng, không đọc nội dung khác)
	mux.HandleFunc("/api/clip-issuer", func(w http.ResponseWriter, r *http.Request) {
		var out []byte
		if runtime.GOOS == "windows" {
			out, _ = hiddenCmd("powershell", "-NoProfile", "-NonInteractive", "-Command", "Get-Clipboard -Raw").Output()
		} else if runtime.GOOS == "darwin" {
			out, _ = exec.Command("pbpaste").Output()
		}
		s := strings.ToLower(strings.TrimSpace(string(out)))
		if reIssuer.MatchString(s) {
			writeJSON(w, map[string]any{"issuer": s})
			return
		}
		writeJSON(w, map[string]any{"issuer": ""})
	})
}
