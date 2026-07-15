"""Upload rambo-portrait.png to Roblox as a Dec/Image and print the asset id."""
from __future__ import annotations

import json
import os
import shutil
import sqlite3
import sys
import tempfile
from pathlib import Path

import urllib.request
import urllib.error
import ssl

try:
    import win32crypt  # type: ignore
except Exception:
    win32crypt = None

PORTRAIT = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait.png")


def chrome_cookie(cookie_path: Path, name: str = ".ROBLOSECURITY") -> str | None:
    if win32crypt is None or not cookie_path.exists():
        return None
    tmp = Path(tempfile.mktemp(suffix=".db"))
    shutil.copy2(cookie_path, tmp)
    try:
        con = sqlite3.connect(str(tmp))
        cur = con.cursor()
        rows = cur.execute(
            "SELECT host_key, name, encrypted_value, value FROM cookies WHERE name = ?",
            (name,),
        ).fetchall()
        con.close()
        for host, cname, enc, val in rows:
            if "roblox" not in (host or "").lower():
                continue
            if val:
                return val.decode("utf-8") if isinstance(val, bytes) else str(val)
            if enc:
                try:
                    decrypted = win32crypt.CryptUnprotectData(enc, None, None, None, 0)[1]
                    return decrypted.decode("utf-8", errors="ignore")
                except Exception as e:
                    print("decrypt fail", host, e, file=sys.stderr)
    finally:
        tmp.unlink(missing_ok=True)
    return None


def find_cookie() -> str | None:
    candidates = [
        Path(os.environ["LOCALAPPDATA"])
        / "Google/Chrome/User Data/Default/Network/Cookies",
        Path(os.environ["LOCALAPPDATA"])
        / "Microsoft/Edge/User Data/Default/Network/Cookies",
        Path(os.environ["LOCALAPPDATA"])
        / "Roblox/RobloxStudio/WebView2/EBWebView/WV2Profile_user_910629900/Network/Cookies",
        Path(os.environ["LOCALAPPDATA"])
        / "Roblox/RobloxStudio/WebView2/EBWebView/Default/Network/Cookies",
        Path(os.environ["LOCALAPPDATA"])
        / "Roblox/UniversalApp/WebView2/EBWebView/Default/Network/Cookies",
    ]
    for path in candidates:
        print("trying", path, path.exists(), file=sys.stderr)
        cookie = chrome_cookie(path)
        if cookie:
            print("got cookie from", path, "len", len(cookie), file=sys.stderr)
            return cookie
    return None


def http(method: str, url: str, headers: dict, data: bytes | None = None):
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read()
            return resp.status, dict(resp.headers), body
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), e.read()


def upload_decal(cookie: str, png: Path) -> int:
    headers = {
        "Cookie": f".ROBLOSECURITY={cookie}",
        "User-Agent": "Roblox/WinInet",
        "Referer": "https://www.roblox.com/",
        "Origin": "https://www.roblox.com",
    }
    # CSRF
    status, resp_headers, body = http("POST", "https://auth.roblox.com/v2/logout", headers)
    csrf = resp_headers.get("x-csrf-token") or resp_headers.get("X-CSRF-TOKEN")
    if not csrf:
        # retry GET
        status, resp_headers, body = http("GET", "https://www.roblox.com/home", headers)
        csrf = resp_headers.get("x-csrf-token") or resp_headers.get("X-CSRF-TOKEN")
    if not csrf:
        raise RuntimeError(f"No CSRF token (status={status}, body={body[:200]!r})")

    headers = {**headers, "X-CSRF-TOKEN": csrf}

    # Modern upload endpoint for images/decals
    png_bytes = png.read_bytes()
    boundary = "----RobloxBoundary7MA4YWxkTrZu0gW"
    filename = "rambo-portrait.png"
    parts = []
    parts.append(f"--{boundary}\r\n".encode())
    parts.append(
        b'Content-Disposition: form-data; name="request"\r\n\r\n'
        + json.dumps(
            {
                "displayName": "RamboDialoguePortrait",
                "description": "Rambo dialogue face icon",
                "creationContext": {"creator": {"creatorType": "User"}, "expectedPrice": 0},
            }
        ).encode()
        + b"\r\n"
    )
    parts.append(f"--{boundary}\r\n".encode())
    parts.append(
        f'Content-Disposition: form-data; name="fileContent"; filename="{filename}"\r\n'
        f"Content-Type: image/png\r\n\r\n".encode()
    )
    parts.append(png_bytes)
    parts.append(b"\r\n")
    parts.append(f"--{boundary}--\r\n".encode())
    payload = b"".join(parts)

    upload_headers = {
        **headers,
        "Content-Type": f"multipart/form-data; boundary={boundary}",
    }

    # Try Open Cloud-ish publish endpoint used by create.roblox.com
    urls = [
        "https://apis.roblox.com/assets/user-auth/v1/assets",
        "https://data.roblox.com/Data/Upload.ashx?assetType=Decal&name=RamboDialoguePortrait&description=Rambo%20face",
    ]

    # First endpoint (new)
    status, resp_headers, body = http("POST", urls[0], upload_headers, payload)
    print("upload1", status, body[:500], file=sys.stderr)
    if status in (200, 201):
        data = json.loads(body.decode())
        # operation path
        if "operationId" in data or "path" in data:
            op = data.get("path") or data.get("operationId")
            print("operation", op, file=sys.stderr)
        asset_id = (
            data.get("assetId")
            or data.get("AssetId")
            or (data.get("response") or {}).get("assetId")
        )
        if asset_id:
            return int(asset_id)

    # Legacy Upload.ashx
    legacy_headers = {
        **headers,
        "Content-Type": "image/png",
    }
    status, resp_headers, body = http("POST", urls[1], legacy_headers, png_bytes)
    print("upload2", status, body[:500], file=sys.stderr)
    text = body.decode("utf-8", errors="ignore")
    try:
        return int(text.strip())
    except Exception:
        pass
    try:
        data = json.loads(text)
        return int(data.get("AssetId") or data.get("assetId"))
    except Exception as e:
        raise RuntimeError(f"Upload failed: {status} {text[:300]}") from e


def main() -> int:
    if not PORTRAIT.exists():
        print("missing portrait", PORTRAIT)
        return 1
    try:
        import pip

        pass
    except Exception:
        pass

    if win32crypt is None:
        os.system("pip install pywin32 -q")
        try:
            import win32crypt as w  # type: ignore

            globals()["win32crypt"] = w
        except Exception as e:
            print("pywin32 missing", e)
            return 2

    cookie = find_cookie()
    if not cookie:
        print("NO_COOKIE")
        return 3
    asset_id = upload_decal(cookie, PORTRAIT)
    print(asset_id)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
