//go:build windows

package main

import "syscall"

func hideWindow() *syscall.SysProcAttr { return &syscall.SysProcAttr{HideWindow: true, CreationFlags: 0x08000000} }
