package main

// Nhiều tài khoản Apple Developer: thêm bằng API key (.p8). Exe kiểm tra key trực tiếp với Apple,
// rồi lưu key vào GitHub secret ASC_KEY_P8_<slot 2–9> (mã hoá bằng khoá công khai của repo) và ghi tài khoản vào kit.json.
// Key .p8 không được lưu trên máy này.

import (
	"bytes"
	"crypto/ecdsa"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"regexp"
	"strings"
	"time"

	"ipa-uploader/internal/xcrypto/box"
)

type acctInfo struct {
	Name   string `json:"name"`
	KeyID  string `json:"key_id"`
	Issuer string `json:"issuer"`
	Team   string `json:"team"`
	Main   bool   `json:"main"`
	Slot   int    `json:"slot,omitempty"`
}

var accts []acctInfo

var (
	reKeyID  = regexp.MustCompile(`^[A-Z0-9]{10}$`)
	reIssuer = regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`)
	reTeam   = regexp.MustCompile(`^[A-Z0-9]{10}$`)
)

// parseAccounts lấy danh sách tài khoản từ kit.json (gọi trong loadKit).
func parseAccounts(raw []byte) {
	var k struct {
		AccountName string `json:"account_name"`
		TeamID      string `json:"team_id"`
		KeyID       string `json:"asc_key_id"`
		Issuer      string `json:"asc_issuer_id"`
		Accounts    []struct {
			Name   string `json:"name"`
			KeyID  string `json:"asc_key_id"`
			Issuer string `json:"asc_issuer_id"`
			Team   string `json:"team_id"`
			Slot   int    `json:"slot"`
		} `json:"accounts"`
	}
	if json.Unmarshal(raw, &k) != nil {
		return
	}
	name := k.AccountName
	if name == "" {
		name = "Tài khoản chính"
	}
	l := []acctInfo{{Name: name, KeyID: k.KeyID, Issuer: k.Issuer, Team: k.TeamID, Main: true}}
	for _, a := range k.Accounts {
		if a.KeyID == "" || a.KeyID == k.KeyID {
			continue
		}
		n := a.Name
		if n == "" {
			n = a.KeyID
		}
		l = append(l, acctInfo{Name: n, KeyID: a.KeyID, Issuer: a.Issuer, Team: a.Team, Slot: a.Slot})
	}
	accts = l
}

// ---------- App Store Connect (kiểm tra key) ----------

func ascJWT(p8, keyID, issuer string) (string, error) {
	blk, _ := pem.Decode([]byte(normalizeP8(p8)))
	if blk == nil {
		return "", errors.New("file .p8 không đúng định dạng")
	}
	k, err := x509.ParsePKCS8PrivateKey(blk.Bytes)
	if err != nil {
		return "", errors.New("file .p8 không đọc được")
	}
	ek, ok := k.(*ecdsa.PrivateKey)
	if !ok {
		return "", errors.New("file .p8 không phải key App Store Connect")
	}
	enc := base64.RawURLEncoding
	h, _ := json.Marshal(map[string]string{"alg": "ES256", "kid": keyID, "typ": "JWT"})
	now := time.Now().Unix()
	p, _ := json.Marshal(map[string]any{"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"})
	msg := enc.EncodeToString(h) + "." + enc.EncodeToString(p)
	sum := sha256.Sum256([]byte(msg))
	r, s, err := ecdsa.Sign(rand.Reader, ek, sum[:])
	if err != nil {
		return "", err
	}
	sig := make([]byte, 64)
	r.FillBytes(sig[:32])
	s.FillBytes(sig[32:])
	return msg + "." + enc.EncodeToString(sig), nil
}

// normalizeP8 sửa key bị mất xuống dòng / thừa khoảng trắng.
func normalizeP8(p8 string) string {
	body := regexp.MustCompile(`-----(BEGIN|END)[^-]*-----`).ReplaceAllString(p8, "")
	body = regexp.MustCompile(`[^A-Za-z0-9+/=]`).ReplaceAllString(body, "")
	var b strings.Builder
	b.WriteString("-----BEGIN PRIVATE KEY-----\n")
	for i := 0; i < len(body); i += 64 {
		j := i + 64
		if j > len(body) {
			j = len(body)
		}
		b.WriteString(body[i:j] + "\n")
	}
	b.WriteString("-----END PRIVATE KEY-----\n")
	return b.String()
}

func ascGet(jwt, path string, out any) (int, error) {
	req, _ := http.NewRequest("GET", "https://api.appstoreconnect.apple.com/v1"+path, nil)
	req.Header.Set("Authorization", "Bearer "+jwt)
	resp, err := (&http.Client{Timeout: 30 * time.Second}).Do(req)
	if err != nil {
		return 0, err
	}
	defer resp.Body.Close()
	b, _ := io.ReadAll(resp.Body)
	if resp.StatusCode < 300 && out != nil {
		_ = json.Unmarshal(b, out)
	}
	return resp.StatusCode, nil
}

// checkKey: key dùng được không, tài khoản có những app nào, Team ID là gì.
func checkKey(p8, keyID, issuer string) (apps []string, team string, err error) {
	jwt, err := ascJWT(p8, keyID, issuer)
	if err != nil {
		return nil, "", err
	}
	var r struct {
		Data []struct {
			Attributes struct{ Name, BundleID string } `json:"attributes"`
		} `json:"data"`
	}
	st, err := ascGet(jwt, "/apps?limit=200&fields[apps]=name,bundleId", &r)
	if err != nil {
		return nil, "", fmt.Errorf("không kết nối được Apple: %v", err)
	}
	switch {
	case st == 401:
		return nil, "", errors.New("Apple không nhận key: Key ID hoặc Issuer ID không khớp với file .p8, hoặc key đã bị thu hồi")
	case st == 403:
		return nil, "", errors.New("key không đủ quyền. Tạo key với quyền Admin (App Store Connect → Users and Access → Integrations)")
	case st >= 300:
		return nil, "", fmt.Errorf("Apple trả lỗi HTTP %d", st)
	}
	for _, a := range r.Data {
		apps = append(apps, a.Attributes.Name)
	}
	var b struct {
		Data []struct {
			Attributes struct {
				SeedID string `json:"seedId"`
			} `json:"attributes"`
		} `json:"data"`
	}
	if st, _ := ascGet(jwt, "/bundleIds?limit=1&fields[bundleIds]=seedId", &b); st < 300 && len(b.Data) > 0 {
		team = b.Data[0].Attributes.SeedID
	}
	return apps, team, nil
}

// ---------- GitHub: secret + kit.json ----------

func putSecret(token, name, value string) error {
	var pk struct {
		KeyID string `json:"key_id"`
		Key   string `json:"key"`
	}
	if err := gh(token, "GET", "https://api.github.com/repos/"+repo+"/actions/secrets/public-key", nil, &pk); err != nil {
		return err
	}
	raw, err := base64.StdEncoding.DecodeString(pk.Key)
	if err != nil || len(raw) != 32 {
		return errors.New("khoá công khai của repo không hợp lệ")
	}
	var pub [32]byte
	copy(pub[:], raw)
	sealed, err := box.SealAnonymous(nil, []byte(value), &pub, rand.Reader)
	if err != nil {
		return err
	}
	return gh(token, "PUT", "https://api.github.com/repos/"+repo+"/actions/secrets/"+name,
		map[string]string{"encrypted_value": base64.StdEncoding.EncodeToString(sealed), "key_id": pk.KeyID}, nil)
}

// editKit đọc kit.json, cho f sửa, rồi ghi lại (1 commit).
func editKit(token, msg string, f func(k map[string]any) error) error {
	var c struct {
		Content string `json:"content"`
		SHA     string `json:"sha"`
	}
	if err := gh(token, "GET", "https://api.github.com/repos/"+repo+"/contents/kit.json", nil, &c); err != nil {
		return err
	}
	raw, err := base64.StdEncoding.DecodeString(strings.ReplaceAll(c.Content, "\n", ""))
	if err != nil {
		return err
	}
	k := map[string]any{}
	if err := json.Unmarshal(raw, &k); err != nil {
		return fmt.Errorf("kit.json sai cú pháp: %v", err)
	}
	if err := f(k); err != nil {
		return err
	}
	var buf bytes.Buffer
	e := json.NewEncoder(&buf)
	e.SetEscapeHTML(false)
	e.SetIndent("", "  ")
	if err := e.Encode(k); err != nil {
		return err
	}
	if err := gh(token, "PUT", "https://api.github.com/repos/"+repo+"/contents/kit.json", map[string]any{
		"message": msg, "content": base64.StdEncoding.EncodeToString(buf.Bytes()), "sha": c.SHA,
	}, nil); err != nil {
		return err
	}
	mu.Lock()
	parseAccounts(buf.Bytes())
	mu.Unlock()
	return nil
}

func ghPermErr(err error, what string) string {
	s := err.Error()
	if strings.Contains(s, "403") || strings.Contains(s, "404") {
		return "Token GitHub chưa có quyền " + what + ". Sửa token (github.com/settings/personal-access-tokens) → Permissions → " +
			what + ": Read and write, lưu lại rồi thử lại."
	}
	return s
}

func handleAccounts(mux *http.ServeMux) {
	mux.HandleFunc("/api/accounts", func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		l := append([]acctInfo(nil), accts...)
		mu.Unlock()
		writeJSON(w, map[string]any{"accounts": l})
	})
	mux.HandleFunc("/api/account/add", func(w http.ResponseWriter, r *http.Request) {
		var body struct{ Name, KeyID, Issuer, Team, P8 string }
		_ = json.NewDecoder(io.LimitReader(r.Body, 64<<10)).Decode(&body)
		keyID := strings.ToUpper(strings.TrimSpace(body.KeyID))
		issuer := strings.ToLower(strings.TrimSpace(body.Issuer))
		team := strings.ToUpper(strings.TrimSpace(body.Team))
		name := strings.Join(strings.Fields(body.Name), " ")
		switch {
		case !reKeyID.MatchString(keyID):
			writeJSON(w, map[string]any{"error": "Key ID gồm 10 ký tự chữ in hoa/số (nằm trong tên file AuthKey_XXXXXXXXXX.p8)."})
			return
		case !reIssuer.MatchString(issuer):
			writeJSON(w, map[string]any{"error": "Issuer ID dạng xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx (ở đầu trang Integrations)."})
			return
		case team != "" && !reTeam.MatchString(team):
			writeJSON(w, map[string]any{"error": "Team ID gồm 10 ký tự, hoặc để trống để tự lấy."})
			return
		case len([]rune(name)) > 40:
			writeJSON(w, map[string]any{"error": "Tên tài khoản tối đa 40 ký tự."})
			return
		}
		mu.Lock()
		for _, a := range accts {
			if a.KeyID == keyID && a.Main {
				mu.Unlock()
				writeJSON(w, map[string]any{"error": "Key này là của tài khoản chính, đã có sẵn."})
				return
			}
		}
		mu.Unlock()
		appsL, autoTeam, err := checkKey(body.P8, keyID, issuer)
		if err != nil {
			writeJSON(w, map[string]any{"error": err.Error()})
			return
		}
		if team == "" {
			team = autoTeam
		}
		if name == "" {
			name = "Tài khoản " + keyID
		}
		// chỗ lưu key: dùng lại chỗ của chính key này nếu thêm lại, không thì chỗ trống nhỏ nhất 2–9
		mu.Lock()
		slot, used := 0, map[int]bool{}
		for _, a := range accts {
			if !a.Main {
				used[a.Slot] = true
				if a.KeyID == keyID {
					slot = a.Slot
				}
			}
		}
		mu.Unlock()
		for i := 2; i <= 9 && slot == 0; i++ {
			if !used[i] {
				slot = i
			}
		}
		if slot == 0 {
			writeJSON(w, map[string]any{"error": "Đã đủ 8 tài khoản thêm. Gỡ bớt một tài khoản trước."})
			return
		}
		token := readToken()
		if err := putSecret(token, fmt.Sprintf("ASC_KEY_P8_%d", slot), normalizeP8(body.P8)); err != nil {
			writeJSON(w, map[string]any{"error": "Không lưu được key lên GitHub: " + ghPermErr(err, "Secrets")})
			return
		}
		err = editKit(token, "Thêm tài khoản Apple "+name, func(k map[string]any) error {
			list, _ := k["accounts"].([]any)
			out := []any{}
			for _, x := range list {
				if m, ok := x.(map[string]any); ok && m["asc_key_id"] == keyID {
					continue
				}
				out = append(out, x)
			}
			a := map[string]any{"name": name, "slot": slot, "asc_key_id": keyID, "asc_issuer_id": issuer}
			if team != "" {
				a["team_id"] = team
			}
			k["accounts"] = append(out, a)
			return nil
		})
		if err != nil {
			writeJSON(w, map[string]any{"error": "Đã lưu key nhưng chưa ghi được kit.json: " + ghPermErr(err, "Contents")})
			return
		}
		_ = gh(token, "POST", "https://api.github.com/repos/"+repo+"/actions/workflows/tf-status.yml/dispatches",
			map[string]any{"ref": "main"}, nil)
		writeJSON(w, map[string]any{"ok": true, "name": name, "apps": appsL, "team": team})
	})
	mux.HandleFunc("/api/account/remove", func(w http.ResponseWriter, r *http.Request) {
		var body struct{ KeyID string }
		_ = json.NewDecoder(r.Body).Decode(&body)
		mu.Lock()
		var found *acctInfo
		for i := range accts {
			if accts[i].KeyID == body.KeyID {
				a := accts[i]
				found = &a
			}
		}
		mu.Unlock()
		if found == nil || found.Main {
			writeJSON(w, map[string]any{"error": "Không gỡ được tài khoản này."})
			return
		}
		token := readToken()
		err := editKit(token, "Gỡ tài khoản Apple "+found.Name, func(k map[string]any) error {
			list, _ := k["accounts"].([]any)
			out := []any{}
			for _, x := range list {
				if m, ok := x.(map[string]any); ok && m["asc_key_id"] == body.KeyID {
					continue
				}
				out = append(out, x)
			}
			k["accounts"] = out
			return nil
		})
		if err != nil {
			writeJSON(w, map[string]any{"error": ghPermErr(err, "Contents")})
			return
		}
		if found.Slot >= 2 && found.Slot <= 9 {
			_ = gh(token, "DELETE", fmt.Sprintf("https://api.github.com/repos/%s/actions/secrets/ASC_KEY_P8_%d", repo, found.Slot), nil, nil)
		}
		_ = gh(token, "POST", "https://api.github.com/repos/"+repo+"/actions/workflows/tf-status.yml/dispatches",
			map[string]any{"ref": "main"}, nil)
		writeJSON(w, map[string]any{"ok": true})
	})
}
