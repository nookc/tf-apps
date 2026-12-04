package main

import (
	_ "embed"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"sync"
	"time"
)

//go:embed ui.html
var uiHTML []byte

type ipaFile struct {
	Name    string `json:"name"`
	Bundle  string `json:"bundle"`
	App     string `json:"app"`
	Version string `json:"version"`
	Build   string `json:"build"`
	Display string `json:"display"`
	SDK     string `json:"sdk"`
	MinOS   string `json:"minos"`
	Warn    string `json:"warn,omitempty"`
	SizeMB  string `json:"size"`
	Allowed bool   `json:"allowed"`
	Error   string `json:"error,omitempty"`
	data    []byte
}

type job struct {
	Stage  int    `json:"stage"` // 1 tải lên GitHub, 2 ký + TestFlight, 3 xong
	Pct    int    `json:"pct"`
	Msg    string `json:"msg"`
	RunURL string `json:"run"`
	Done   bool   `json:"done"`
	OK     bool   `json:"ok"`
	TF     string `json:"tf"`
}

var (
	mu        sync.Mutex
	files     = map[string]*ipaFile{}
	jobs      = map[string]*job{}
	preloaded string
	lastPing  = time.Now()
	running   int
)

func inspect(name string, data []byte) *ipaFile {
	f := &ipaFile{Name: name, SizeMB: fmt.Sprintf("%.1f", float64(len(data))/1048576), data: data}
	bid, ver, build, disp, err := readIPAFull(data)
	if err != nil {
		f.Error = err.Error()
		return f
	}
	f.Bundle, f.Version, f.Build, f.Display = bid, ver, build, disp
	exe := ""
	if info, e := readInfo(data); e == nil {
		f.SDK, f.MinOS, exe = info["DTPlatformVersion"], info["MinimumOSVersion"], info["CFBundleExecutable"]
	}
	// IPA phải đúng là app đó: không nhận app khác đổi Bundle ID để vào chỗ app đã được Apple duyệt
	if a, ok := apps[bid]; ok && a.Exe != "" && exe != a.Exe {
		f.App = a.Name
		f.Error = fmt.Sprintf("File này là app '%s', không phải %s. Mỗi app trên TestFlight chỉ nhận đúng bản build của chính nó; đổi Bundle ID của app khác để đưa vào đây sẽ không được tải lên.", exe, a.Name)
		return f
	}
	if major(f.SDK) > 0 && major(f.SDK) < minSDK {
		f.App = apps[bid].Name
		f.Error = fmt.Sprintf("IPA này build bằng SDK iOS %s. Apple chỉ nhận app build bằng Xcode %d (SDK iOS %d) trở lên nên sẽ từ chối. Cần build lại bằng Xcode %d.", f.SDK, minSDK, minSDK, minSDK)
		return f
	}
	if major(f.MinOS) > 0 && major(f.MinOS) < 13 {
		f.Warn = fmt.Sprintf("iOS tối thiểu trong IPA là %s. Apple chỉ nhận từ iOS 13, nên khi tải lên sẽ tự nâng lên 13.0 (máy iOS 10–12 không cài được).", f.MinOS)
	}
	if a, ok := apps[bid]; ok {
		f.App, f.Allowed = a.Name, true
	} else {
		f.Error = "Bundle ID " + bid + " chưa có app nào trên App Store Connect (các app đang có: " + appNames() + "). Tạo app trên App Store Connect trước, rồi bấm Làm mới."
	}
	return f
}

// Apple chỉ nhận app build bằng SDK iOS 26 trở lên (từ 28/4/2026)
const minSDK = 26

func major(v string) int {
	n := 0
	for _, c := range v {
		if c < '0' || c > '9' {
			break
		}
		n = n*10 + int(c-'0')
	}
	return n
}

func newID() string { return fmt.Sprintf("%d", time.Now().UnixNano()) }

func writeJSON(w http.ResponseWriter, v any) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(v)
}

func readToken() string {
	b, err := os.ReadFile(tokenPath())
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(b))
}

func main() {
	repo = loadRepo()
	if t := readToken(); t != "" && repo != "" {
		if err := loadKit(t); err != nil {
			kitErr = err.Error()
		}
		_, _ = fetchStatus(t)
	}
	if len(os.Args) > 1 {
		if b, err := os.ReadFile(os.Args[1]); err == nil {
			f := inspect(filepath.Base(os.Args[1]), b)
			id := newID()
			files[id] = f
			preloaded = id
		}
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		_, _ = w.Write(uiHTML)
	})
	mux.HandleFunc("/api/state", func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		lastPing = time.Now()
		var pre any
		if f, ok := files[preloaded]; ok && preloaded != "" {
			pre = map[string]any{"id": preloaded, "file": f}
		}
		writeJSON(w, map[string]any{"hasToken": readToken() != "" && repo != "", "preloaded": pre, "tokenPath": tokenPath(),
			"repo": repo, "kitErr": kitErr, "apps": len(apps)})
	})
	mux.HandleFunc("/api/token", func(w http.ResponseWriter, r *http.Request) {
		var body struct{ Token, Repo string }
		_ = json.NewDecoder(r.Body).Decode(&body)
		t := strings.TrimSpace(body.Token)
		rp := strings.Trim(strings.TrimSpace(strings.TrimPrefix(strings.TrimPrefix(body.Repo, "https://"), "github.com/")), "/")
		if !regexp.MustCompile(`^[\w.-]+/[\w.-]+$`).MatchString(rp) {
			writeJSON(w, map[string]any{"error": "Repo phải có dạng ten-github/ten-repo."})
			return
		}
		if t == "" {
			writeJSON(w, map[string]any{"error": "Chưa dán token."})
			return
		}
		if err := gh(t, "GET", "https://api.github.com/repos/"+rp, nil, nil); err != nil {
			writeJSON(w, map[string]any{"error": "Token không dùng được với repo " + rp + ". Kiểm tra lại tên repo, quyền và repo đã chọn khi tạo token."})
			return
		}
		mu.Lock()
		old := repo
		repo = rp
		err := loadKit(t)
		if err != nil {
			repo = old
		}
		mu.Unlock()
		if err != nil {
			writeJSON(w, map[string]any{"error": err.Error()})
			return
		}
		_ = os.MkdirAll(cfgDir(), 0o700)
		if err := os.WriteFile(tokenPath(), []byte(t), 0o600); err != nil {
			writeJSON(w, map[string]any{"error": err.Error()})
			return
		}
		_ = os.WriteFile(repoPath(), []byte(rp), 0o600)
		_, _ = fetchStatus(t)
		writeJSON(w, map[string]any{"ok": true})
	})
	mux.HandleFunc("/api/forget-token", func(w http.ResponseWriter, r *http.Request) {
		_ = os.Remove(tokenPath())
		mu.Lock()
		repo = ""
		mu.Unlock()
		writeJSON(w, map[string]any{"ok": true})
	})
	mux.HandleFunc("/api/inspect", func(w http.ResponseWriter, r *http.Request) {
		data, err := io.ReadAll(r.Body)
		if err != nil {
			writeJSON(w, map[string]any{"error": err.Error()})
			return
		}
		name, _ := url.QueryUnescape(r.Header.Get("X-Filename"))
		f := inspect(name, data)
		id := newID()
		mu.Lock()
		files = map[string]*ipaFile{id: f} // chỉ giữ file mới nhất trong bộ nhớ
		mu.Unlock()
		writeJSON(w, map[string]any{"id": id, "file": f})
	})
	mux.HandleFunc("/api/start", func(w http.ResponseWriter, r *http.Request) {
		var body struct{ ID, Version, Name, Build, Link string }
		_ = json.NewDecoder(r.Body).Decode(&body)
		mu.Lock()
		f := files[body.ID]
		mu.Unlock()
		v := strings.TrimLeft(strings.TrimSpace(body.Version), "vV")
		if f == nil || !f.Allowed {
			writeJSON(w, map[string]any{"error": "Chưa có IPA hợp lệ."})
			return
		}
		if v != "" && !regexp.MustCompile(`^\d+(\.\d+){1,2}$`).MatchString(v) {
			writeJSON(w, map[string]any{"error": "Phiên bản phải dạng 1.0.2 hoặc để trống."})
			return
		}
		name := strings.Join(strings.Fields(body.Name), " ")
		if len([]rune(name)) > 30 {
			writeJSON(w, map[string]any{"error": "Tên hiển thị tối đa 30 ký tự."})
			return
		}
		if name == f.Display {
			name = "" // không đổi
		}
		bld := strings.TrimSpace(body.Build)
		if bld != "" && !regexp.MustCompile(`^\d{1,9}$`).MatchString(bld) {
			writeJSON(w, map[string]any{"error": "Số build chỉ gồm chữ số, vd 15, hoặc để trống."})
			return
		}
		link := strings.TrimSpace(body.Link)
		if link != "" && !regexp.MustCompile(`^https://testflight\.apple\.com/join/[A-Za-z0-9]+/?$`).MatchString(link) {
			writeJSON(w, map[string]any{"error": "Link TestFlight phải có dạng https://testflight.apple.com/join/XXXXXXXX hoặc để trống."})
			return
		}
		token := readToken()
		if token == "" {
			writeJSON(w, map[string]any{"error": "Chưa có GitHub token."})
			return
		}
		id := newID()
		j := &job{Stage: 1, Msg: "Đang tạo Release…"}
		mu.Lock()
		jobs[id] = j
		running++
		mu.Unlock()
		go func() {
			runJob(token, f, v, name, bld, link, j)
			mu.Lock()
			running--
			mu.Unlock()
		}()
		writeJSON(w, map[string]any{"job": id})
	})
	mux.HandleFunc("/api/job", func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		lastPing = time.Now()
		writeJSON(w, jobs[r.URL.Query().Get("id")])
	})
	mux.HandleFunc("/api/status", func(w http.ResponseWriter, r *http.Request) {
		st, err := fetchStatus(readToken())
		if err != nil {
			writeJSON(w, map[string]any{"error": "Chưa đọc được trạng thái TestFlight (bấm Làm mới để tạo)."})
			return
		}
		mu.Lock()
		names := map[string]string{}
		for k, v := range apps {
			names[k] = v.Name
		}
		mu.Unlock()
		writeJSON(w, map[string]any{"status": st, "names": names})
	})
	mux.HandleFunc("/api/refresh", func(w http.ResponseWriter, r *http.Request) {
		err := gh(readToken(), "POST", "https://api.github.com/repos/"+repo+"/actions/workflows/tf-status.yml/dispatches",
			map[string]any{"ref": "main"}, nil)
		if err != nil {
			writeJSON(w, map[string]any{"error": "Không làm mới được (token cần quyền Actions: Read and write)."})
			return
		}
		writeJSON(w, map[string]any{"ok": true})
	})
	// Tạo nhóm TestFlight mới có link công khai (chạy workflow tf-group.yml trên GitHub)
	mux.HandleFunc("/api/newgroup", func(w http.ResponseWriter, r *http.Request) {
		var body struct{ Bundle, Name string }
		_ = json.NewDecoder(r.Body).Decode(&body)
		name := strings.Join(strings.Fields(body.Name), " ")
		if name == "" || len([]rune(name)) > 50 {
			writeJSON(w, map[string]any{"error": "Tên nhóm phải có 1–50 ký tự."})
			return
		}
		mu.Lock()
		_, ok := apps[body.Bundle]
		mu.Unlock()
		if !ok {
			writeJSON(w, map[string]any{"error": "Chưa chọn app."})
			return
		}
		err := gh(readToken(), "POST", "https://api.github.com/repos/"+repo+"/actions/workflows/tf-group.yml/dispatches",
			map[string]any{"ref": "main", "inputs": map[string]string{"bundle": body.Bundle, "name": name}}, nil)
		if err != nil {
			writeJSON(w, map[string]any{"error": "Không tạo được link (token cần quyền Actions: Read and write): " + err.Error()})
			return
		}
		writeJSON(w, map[string]any{"ok": true, "name": name})
	})
	handleAccounts(mux)
	handleKeyWizard(mux)
	mux.HandleFunc("/api/open", func(w http.ResponseWriter, r *http.Request) {
		u := r.URL.Query().Get("u")
		if strings.HasPrefix(u, "https://") {
			openURL(u)
		}
		writeJSON(w, map[string]any{"ok": true})
	})

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		panic(err)
	}
	addr := "http://" + ln.Addr().String() + "/"
	win := openWindow(addr)

	// Tự thoát khi đóng cửa sổ (và không có việc đang chạy).
	// Có cửa sổ riêng: chờ tiến trình cửa sổ kết thúc. Không có (mở bằng trình duyệt thường): dựa vào ping,
	// cho dư 10 phút vì trình duyệt làm chậm hẹn giờ khi cửa sổ bị ẩn/thu nhỏ (vd lúc đang đi tạo token).
	exitWhenIdle := func() {
		for {
			mu.Lock()
			busy := running > 0
			mu.Unlock()
			if !busy {
				os.Exit(0)
			}
			time.Sleep(5 * time.Second)
		}
	}
	if win != nil {
		go func() {
			start := time.Now()
			_ = win.Wait()
			if time.Since(start) > 5*time.Second {
				exitWhenIdle()
			}
			// cửa sổ giao cho tiến trình khác (đã mở sẵn): dùng ping
			pingWatch(exitWhenIdle)
		}()
	} else {
		go pingWatch(exitWhenIdle)
	}
	_ = http.Serve(ln, mux)
}

// fetchStatus đọc status.json (nhánh tf-status): build hiện tại + link TestFlight của mọi app trong tài khoản Apple.
// App có trong status nhưng chưa có trong kit.json được tự thêm vào danh sách (tự nhận app).
func fetchStatus(token string) (map[string]any, error) {
	var c struct {
		Content string `json:"content"`
	}
	if err := gh(token, "GET", "https://api.github.com/repos/"+repo+"/contents/status.json?ref=tf-status", nil, &c); err != nil {
		return nil, err
	}
	raw, err := base64.StdEncoding.DecodeString(strings.ReplaceAll(c.Content, "\n", ""))
	if err != nil {
		return nil, err
	}
	var st map[string]any
	if err := json.Unmarshal(raw, &st); err != nil {
		return nil, err
	}
	mu.Lock()
	defer mu.Unlock()
	if as, ok := st["apps"].(map[string]any); ok {
		for bid, v := range as {
			m, ok := v.(map[string]any)
			if !ok {
				continue
			}
			a, known := apps[bid]
			if !known {
				name, _ := m["name"].(string)
				short := bid[strings.LastIndex(bid, ".")+1:]
				a = appInfo{Name: name, Short: short}
			}
			if l, ok := m["link"].(string); ok && l != "" {
				a.TestFlight = l
			}
			apps[bid] = a
		}
	}
	return st, nil
}

func set(j *job, f func(j *job)) {
	mu.Lock()
	f(j)
	mu.Unlock()
}

func runJob(token string, f *ipaFile, ver, newName, build, link string, j *job) {
	fail := func(msg string) {
		set(j, func(j *job) { j.Done, j.OK, j.Msg = true, false, msg })
	}
	app := apps[f.Bundle]
	tag := fmt.Sprintf("%s-%s", app.Short, time.Now().Format("20060102-150405"))
	title := app.Name
	if ver != "" {
		title += " v" + ver
	}
	notes := "Tải lên từ IPA Uploader: " + f.Name
	if newName != "" {
		notes += "\nname: " + newName
	}
	if build != "" {
		notes += "\nbuild: " + build
	}
	if link != "" {
		notes += "\nlink: " + link
	}
	var rel struct {
		ID        int64  `json:"id"`
		UploadURL string `json:"upload_url"`
	}
	if err := gh(token, "POST", "https://api.github.com/repos/"+repo+"/releases", map[string]any{
		"tag_name": tag, "target_commitish": "main", "name": title, "draft": true,
		"body": notes,
	}, &rel); err != nil {
		fail("Không tạo được Release: " + err.Error())
		return
	}
	name := regexp.MustCompile(`[^\w.-]`).ReplaceAllString(f.Name, "_")
	up := strings.Split(rel.UploadURL, "{")[0] + "?name=" + url.QueryEscape(name)
	set(j, func(j *job) { j.Msg = "Đang tải IPA lên GitHub…" })
	if err := uploadAsset(token, up, f.data, func(done, total int64) {
		set(j, func(j *job) { j.Pct = int(done * 100 / total) })
	}); err != nil {
		fail("Tải IPA lên GitHub lỗi: " + err.Error())
		return
	}
	if err := gh(token, "PATCH", fmt.Sprintf("https://api.github.com/repos/%s/releases/%d", repo, rel.ID),
		map[string]any{"draft": false}, nil); err != nil {
		fail("Không publish được Release: " + err.Error())
		return
	}
	started := time.Now()
	set(j, func(j *job) { j.Stage, j.Pct, j.Msg = 2, 0, "Đang chờ GitHub bắt đầu…" })

	var runID int64
	for i := 0; i < 50 && runID == 0; i++ {
		time.Sleep(6 * time.Second)
		var runs struct {
			WorkflowRuns []struct {
				ID         int64  `json:"id"`
				HeadBranch string `json:"head_branch"`
				HTMLURL    string `json:"html_url"`
			} `json:"workflow_runs"`
		}
		if gh(token, "GET", fmt.Sprintf("https://api.github.com/repos/%s/actions/workflows/%s/runs?event=release&per_page=10", repo, workflow), nil, &runs) != nil {
			continue
		}
		for _, r := range runs.WorkflowRuns {
			if r.HeadBranch == tag {
				runID = r.ID
				u := r.HTMLURL
				set(j, func(j *job) { j.RunURL = u })
				break
			}
		}
	}
	if runID == 0 {
		fail("Chưa thấy workflow chạy. Mở tab Actions của repo để xem.")
		set(j, func(j *job) { j.RunURL = "https://github.com/" + repo + "/actions" })
		return
	}
	for {
		time.Sleep(10 * time.Second)
		var run struct {
			Status     string `json:"status"`
			Conclusion string `json:"conclusion"`
		}
		if gh(token, "GET", fmt.Sprintf("https://api.github.com/repos/%s/actions/runs/%d", repo, runID), nil, &run) != nil {
			continue
		}
		el := time.Since(started).Round(time.Second)
		// ước lượng tiến độ theo thời gian (thường ~7 phút)
		pct := int(el.Seconds() * 100 / 420)
		if pct > 95 {
			pct = 95
		}
		set(j, func(j *job) { j.Pct, j.Msg = pct, fmt.Sprintf("Đang ký và tải lên TestFlight · %s", el) })
		if run.Status != "completed" {
			continue
		}
		if run.Conclusion == "success" {
			set(j, func(j *job) {
				tf := app.TestFlight
				if link != "" {
					tf = link
				}
				j.Stage, j.Pct, j.Done, j.OK, j.TF = 3, 100, true, true, tf
				j.Msg = app.Name + " đã lên TestFlight. Apple xử lý thêm khoảng 5–30 phút thì người thử thấy bản mới."
			})
		} else {
			fail("Workflow báo lỗi (" + run.Conclusion + "). Bấm Xem log để biết chi tiết.")
		}
		return
	}
}

// Mở cửa sổ kiểu app bằng Edge/Chrome; không có thì mở trình duyệt mặc định.
func pingWatch(exit func()) {
	for {
		time.Sleep(5 * time.Second)
		mu.Lock()
		idle := time.Since(lastPing) > 10*time.Minute
		mu.Unlock()
		if idle {
			exit()
		}
	}
}

func openWindow(addr string) *exec.Cmd {
	args := []string{"--app=" + addr, "--window-size=580,900", "--new-window",
		"--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows"}
	if runtime.GOOS == "windows" {
		cands := []string{
			os.Getenv("ProgramFiles(x86)") + `\Microsoft\Edge\Application\msedge.exe`,
			os.Getenv("ProgramFiles") + `\Microsoft\Edge\Application\msedge.exe`,
			os.Getenv("ProgramFiles") + `\Google\Chrome\Application\chrome.exe`,
			os.Getenv("LocalAppData") + `\Google\Chrome\Application\chrome.exe`,
		}
		for _, c := range cands {
			if _, err := os.Stat(c); err == nil {
				prof := filepath.Join(os.TempDir(), "ipa-uploader-window")
				cmd := exec.Command(c, append(args, "--user-data-dir="+prof)...)
				if cmd.Start() == nil {
					return cmd
				}
			}
		}
	}
	openURL(addr)
	return nil
}
