//go:build windows

package main

import "syscall"

// Cho cửa sổ CMD hiển thị đúng tiếng Việt (UTF-8).
func consoleUTF8() {
	k := syscall.NewLazyDLL("kernel32.dll")
	k.NewProc("SetConsoleOutputCP").Call(65001)
	k.NewProc("SetConsoleCP").Call(65001)
}
