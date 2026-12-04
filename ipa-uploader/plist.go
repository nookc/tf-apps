package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"html"
	"regexp"
	"unicode/utf16"
)

// parsePlist trả về các khoá dạng chuỗi ở cấp trên cùng của Info.plist (XML hoặc binary).
func parsePlist(b []byte) (map[string]string, error) {
	if bytes.HasPrefix(b, []byte("bplist00")) {
		return parseBinary(b)
	}
	out := map[string]string{}
	re := regexp.MustCompile(`(?s)<key>([^<]*)</key>\s*<string>([^<]*)</string>`)
	for _, m := range re.FindAllSubmatch(b, -1) {
		out[html.UnescapeString(string(m[1]))] = html.UnescapeString(string(m[2]))
	}
	if len(out) == 0 {
		return nil, fmt.Errorf("plist không có khoá nào")
	}
	return out, nil
}

func parseBinary(b []byte) (map[string]string, error) {
	if len(b) < 40 {
		return nil, fmt.Errorf("bplist quá ngắn")
	}
	tr := b[len(b)-32:]
	offSize := int(tr[6])
	refSize := int(tr[7])
	numObj := binary.BigEndian.Uint64(tr[8:16])
	top := binary.BigEndian.Uint64(tr[16:24])
	tableOff := binary.BigEndian.Uint64(tr[24:32])
	readN := func(p []byte) uint64 {
		var v uint64
		for _, c := range p {
			v = v<<8 | uint64(c)
		}
		return v
	}
	if tableOff+numObj*uint64(offSize) > uint64(len(b)) {
		return nil, fmt.Errorf("bplist hỏng")
	}
	offset := func(i uint64) uint64 {
		p := tableOff + i*uint64(offSize)
		return readN(b[p : p+uint64(offSize)])
	}
	// độ dài object: nibble thấp, 0xF thì đọc số nguyên kế tiếp
	length := func(pos uint64) (uint64, uint64) {
		n := uint64(b[pos] & 0x0F)
		if n != 0x0F {
			return n, pos + 1
		}
		m := b[pos+1]
		sz := uint64(1) << (m & 0x0F)
		return readN(b[pos+2 : pos+2+sz]), pos + 2 + sz
	}
	str := func(i uint64) (string, bool) {
		pos := offset(i)
		if pos >= uint64(len(b)) {
			return "", false
		}
		switch b[pos] >> 4 {
		case 0x5: // ASCII
			n, s := length(pos)
			return string(b[s : s+n]), true
		case 0x6: // UTF-16BE
			n, s := length(pos)
			u := make([]uint16, n)
			for k := uint64(0); k < n; k++ {
				u[k] = binary.BigEndian.Uint16(b[s+2*k:])
			}
			return string(utf16.Decode(u)), true
		case 0x8: // UTF-8 (hiếm)
			n, s := length(pos)
			return string(b[s : s+n]), true
		}
		return "", false
	}
	pos := offset(top)
	if b[pos]>>4 != 0xD {
		return nil, fmt.Errorf("bplist: gốc không phải dict")
	}
	n, s := length(pos)
	out := map[string]string{}
	for k := uint64(0); k < n; k++ {
		kr := readN(b[s+k*uint64(refSize) : s+(k+1)*uint64(refSize)])
		vr := readN(b[s+(n+k)*uint64(refSize) : s+(n+k+1)*uint64(refSize)])
		key, ok := str(kr)
		if !ok {
			continue
		}
		if v, ok := str(vr); ok {
			out[key] = v
		}
	}
	return out, nil
}
