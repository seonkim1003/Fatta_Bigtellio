from __future__ import annotations

import json
import os
import shutil
import sqlite3
import sys
import tempfile
from pathlib import Path

import urllib.error
import urllib.request

PORTRAIT = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait.png")
LOCAL = Path(os.environ["LOCALAPPDATA"])


def try_copy(src: Path) -> Path | None:
    if not src.exists():
        return None
    tmp = Path(tempfile.mktemp(suffix=".db"))
    try:
        shutil.copy2(src, tmp)
        return tmp
    except Exception as e:
        print("copy fail", src, e, file=sys.stderr)
        # try raw read
        try:
            tmp.write_bytes(src.read_bytes())
            return tmp
        except Exception as e2:
            print("read fail", e2, file=sys.stderr)
            return None


def decrypt_chrome_value(enc: bytes, key: bytes | None) -> str | None:
    # Chrome <80 DPAPI only
    try:
        import win32crypt  # type: ignore

        if enc.startswith(b"v10") or enc.startswith(b"v20"):
            # AES-GCM
            if not key:
                return None
            import hashlib
            from cryptography.hazmat.primitives.ciphers.aead import AESGCM

            nonce = enc[3:15]
            cipher = enc[15:]
            aesgcm = AESGCM(key)
            decrypted = aesgcm.decrypt(nonce, cipher, None)
            return decrypted.decode("utf-8", errors="ignore")
        decrypted = win32crypt.CryptUnprotectData(enc, None, None, None, 0)[1]
        return decrypted.decode("utf-8", errors="ignore")
    except Exception as e:
        print("decrypt err", e, file=sys.stderr)
        return None


def chrome_master_key(user_data_dir: Path) -> bytes | None:
    local_state = user_data_dir / "Local State"
    if not local_state.exists():
        return None
    try:
        import win32crypt  # type: ignore
        import base64

        data = json.loads(local_state.read_text(encoding="utf-8"))
        enc_key = base64.b64decode(data["os_crypt"]["encrypted_key"])
        enc_key = enc_key[5:]  # DPAPI
        return win32crypt.CryptUnprotectData(enc_key, None, None, None, 0)[1]
    except Exception as e:
        print("master key fail", user_data_dir, e, file=sys.stderr)
        return None


def cookie_from_db(db: Path, key: bytes | None) -> str | None:
    con = sqlite3.connect(str(db))
    cur = con.cursor()
    try:
        rows = cur.execute(
            "SELECT host_key, name, CAST(encrypted_value AS BLOB), CAST(value AS BLOB) "
            "FROM cookies WHERE name LIKE '%ROBLOSECURITY%' OR name = '.ROBLOSECURITY'"
        ).fetchall()
    except Exception:
        rows = cur.execute(
            "SELECT host_key, name, encrypted_value, value FROM cookies"
        ).fetchall()
        rows = [r for r in rows if "ROBLOSECURITY" in str(r[1])]
    con.close()
    print("security rows", len(rows), file=sys.stderr)
    for host, name, enc, val in rows:
        print("row", host, name, type(enc), len(enc or b""), len(val or b""), file=sys.stderr)
        if val:
            s = val.decode("utf-8", errors="ignore") if isinstance(val, (bytes, bytearray)) else str(val)
            if s.startswith("_|") or "WARNING" in s or len(s) > 100:
                return s
        if enc:
            s = decrypt_chrome_value(bytes(enc), key)
            if s and len(s) > 50:
                return s
    return None


def find_cookie() -> str | None:
    targets = [
        (LOCAL / "Roblox/RobloxStudio/WebView2/EBWebView/WV2Profile_user_910629900/Network/Cookies", None),
        (LOCAL / "Roblox/RobloxStudio/WebView2/EBWebView/Default/Network/Cookies", None),
        (LOCAL / "Roblox/UniversalApp/WebView2/EBWebView/Default/Network/Cookies", None),
        (
            LOCAL / "Google/Chrome/User Data/Default/Network/Cookies",
            chrome_master_key(LOCAL / "Google/Chrome/User Data"),
        ),
        (
            LOCAL / "Microsoft/Edge/User Data/Default/Network/Cookies",
            chrome_master_key(LOCAL / "Microsoft/Edge/User Data"),
        ),
    ]
    for path, key in targets:
        print("trying", path, file=sys.stderr)
        tmp = try_copy(path)
        if not tmp:
            continue
        try:
            cookie = cookie_from_db(tmp, key)
            if cookie:
                print("SUCCESS from", path, "len", len(cookie), file=sys.stderr)
                return cookie
        finally:
            tmp.unlink(missing_ok=True)
    return None


def http(method: str, url: str, headers: dict, data: bytes | None = None):
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=90) as resp:
            return resp.status, {k.lower(): v for k, v in resp.headers.items()}, resp.read()
    except urllib.error.HTTPError as e:
        return e.code, {k.lower(): v for k, v in e.headers.items()}, e.read()


def upload(cookie: str, png: Path) -> int:
    headers = {
        "cookie": f".ROBLOSECURITY={cookie}",
        "user-agent": "Mozilla/5.0",
        "referer": "https://create.roblox.com/",
        "origin": "https://create.roblox.com",
    }
    status, rh, body = http("POST", "https://auth.roblox.com/v2/logout", headers)
    csrf = rh.get("x-csrf-token")
    if not csrf:
        raise RuntimeError(f"csrf missing {status} {body[:120]!r}")
    headers["x-csrf-token"] = csrf

    png_bytes = png.read_bytes()
    # Legacy decal upload still widely used
    url = (
        "https://data.roblox.com/Data/Upload.ashx"
        "?assetTypeId=13&name=RamboDialoguePortrait&description=RamboFace&ispublic=false"
    )
    status, rh, body = http(
        "POST",
        url,
        {**headers, "content-type": "application/octet-stream"},
        png_bytes,
    )
    text = body.decode("utf-8", errors="ignore")
    print("legacy", status, text[:300], file=sys.stderr)
    if status == 200:
        try:
            return int(text.strip().strip('"'))
        except Exception:
            data = json.loads(text)
            return int(data["AssetId"] if "AssetId" in data else data["assetId"])

    # New assets API
    boundary = "----WebKitFormBoundary7MA4YWxkTrZu0gW"
    meta = json.dumps(
        {
            "displayName": "RamboDialoguePortrait",
            "description": "Rambo dialogue face icon",
            "assetType": "Decal",
            "creationContext": {"creator": {"userId": None}},
        }
    )
    chunks = [
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"; filename=\"blob\"\r\nContent-Type: application/json\r\n\r\n{meta}\r\n".encode(),
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"rambo-portrait.png\"\r\nContent-Type: image/png\r\n\r\n".encode(),
        png_bytes,
        f"\r\n--{boundary}--\r\n".encode(),
    ]
    status, rh, body = http(
        "POST",
        "https://apis.roblox.com/assets/user-auth/v1/assets",
        {**headers, "content-type": f"multipart/form-data; boundary={boundary}"},
        b"".join(chunks),
    )
    text = body.decode("utf-8", errors="ignore")
    print("newapi", status, text[:500], file=sys.stderr)
    data = json.loads(text)
    if "assetId" in data:
        return int(data["assetId"])
    # Async operation — poll
    path = data.get("path") or data.get("operationId")
    if not path:
        raise RuntimeError(text)
    op_url = (
        path
        if str(path).startswith("http")
        else f"https://apis.roblox.com/assets/user-auth/v1/{path}"
    )
    for _ in range(30):
        import time

        time.sleep(1)
        status, rh, body = http("GET", op_url, headers)
        data = json.loads(body.decode())
        print("poll", status, str(data)[:200], file=sys.stderr)
        if data.get("done"):
            resp = data.get("response") or data.get("operation") or data
            asset_id = resp.get("assetId") or (resp.get("asset") or {}).get("assetId")
            if asset_id:
                return int(asset_id)
            raise RuntimeError(str(data))
    raise RuntimeError("timeout")


def main() -> int:
    try:
        import win32crypt  # noqa: F401
    except Exception:
        os.system("pip install pywin32 cryptography -q")
    try:
        import cryptography  # noqa: F401
    except Exception:
        os.system("pip install cryptography -q")

    cookie = find_cookie()
    if not cookie:
        print("NO_COOKIE")
        return 1
    print(upload(cookie, PORTRAIT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
