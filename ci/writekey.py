#!/usr/bin/env python3
"""Ghi key .p8 từ biến môi trường P8 ra file PEM chuẩn (sửa lỗi dán mất xuống dòng, CRLF, khoảng trắng).
Không in nội dung key ra log."""
import os
import re
import sys
import textwrap

raw = os.environ.get("P8", "")
body = re.sub(r"-----(BEGIN|END)[^-]*-----", "", raw)
body = re.sub(r"[^A-Za-z0-9+/=]", "", body)
if not body:
    sys.exit("Secret ASC_KEY_P8 rỗng")
pem = "-----BEGIN PRIVATE KEY-----\n" + "\n".join(textwrap.wrap(body, 64)) + "\n-----END PRIVATE KEY-----\n"
path = sys.argv[1]
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w") as f:
    f.write(pem)
os.chmod(path, 0o600)
try:
    from cryptography.hazmat.primitives.serialization import load_pem_private_key
    k = load_pem_private_key(pem.encode(), password=None)
    print("Key hợp lệ:", type(k).__name__, getattr(getattr(k, "curve", None), "name", ""))
except ImportError:
    print("Đã ghi key (chưa kiểm tra được vì thiếu thư viện cryptography)")
except Exception as e:
    sys.exit(f"Key không đọc được ({type(e).__name__}). Kiểm tra lại nội dung secret ASC_KEY_P8 (dán cả file .p8).")
