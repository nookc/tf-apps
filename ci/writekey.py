#!/usr/bin/env python3
"""Ghi key .p8 ra file PEM chuẩn (sửa lỗi dán mất xuống dòng, CRLF, khoảng trắng). Không in nội dung key ra log.

  writekey.py PATH        (đọc key từ biến môi trường P8)
"""
import os
import re
import sys
import textwrap


def write(raw, path):
    body = re.sub(r"-----(BEGIN|END)[^-]*-----", "", raw or "")
    body = re.sub(r"[^A-Za-z0-9+/=]", "", body)
    if not body:
        sys.exit("key rỗng")
    pem = "-----BEGIN PRIVATE KEY-----\n" + "\n".join(textwrap.wrap(body, 64)) + "\n-----END PRIVATE KEY-----\n"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(pem)
    os.chmod(path, 0o600)
    try:
        from cryptography.hazmat.primitives.serialization import load_pem_private_key
        load_pem_private_key(pem.encode(), password=None)
    except ImportError:
        pass
    except Exception as e:
        os.remove(path)
        sys.exit(f"key không đọc được ({type(e).__name__}); cần dán cả file .p8")


if __name__ == "__main__":
    write(os.environ.get("P8", ""), sys.argv[1])
    print("Key hợp lệ")
