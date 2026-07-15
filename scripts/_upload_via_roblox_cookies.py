"""Decrypt RobloxCookies.dat and upload rambo-portrait.png as a Dec."""
from __future__ import annotations

import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

PORTRAIT = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait.png")
COOKIE_FILE = Path(os.environ["LOCALAPPDATA"]) / "Roblox" / "LocalStorage" / "RobloxCookies.dat"


def get_cookie() -> str:
    import win32crypt  # type: ignore

    data = json.loads(COOKIE_FILE.read_text(encoding="utf-8"))
    blob = base64.b64decode(data["CookiesData"])
    plain = win32crypt.CryptUnprotectData(blob, None, None, None, 0)[1].decode("utf-8", "ignore")
    # plain may be cookie header fragments or JSON
    if ".ROBLOSECURITY" in plain or "_|WARNING" in plain:
        # extract cookie value
        import re

        m = re.search(r"(_\|WARNING:-DO-NOT-SHARE-THIS[^\s;\"']+)", plain)
        if m:
            return m.group(1)
        m = re.search(r"\.ROBLOSECURITY=([^;\s]+)", plain)
        if m:
            return m.group(1)
    # sometimes the whole decrypted string IS the cookie
    if plain.startswith("_|WARNING"):
        return plain.strip().strip('"')
    print("decrypted preview:", plain[:120].replace("\n", " "), file=sys.stderr)
    raise RuntimeError("Could not find .ROBLOSECURITY in RobloxCookies.dat")


def http(method: str, url: str, headers: dict, body: bytes | None = None):
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=90) as resp:
            return resp.status, {k.lower(): v for k, v in resp.headers.items()}, resp.read()
    except urllib.error.HTTPError as e:
        return e.code, {k.lower(): v for k, v in e.headers.items()}, e.read()


def upload(cookie: str) -> int:
    headers = {
        "cookie": f".ROBLOSECURITY={cookie}",
        "user-agent": "RobloxStudio/WinInet",
        "referer": "https://www.roblox.com/build/upload",
        "origin": "https://www.roblox.com",
    }
    status, rh, body = http("POST", "https://auth.roblox.com/v2/logout", headers)
    csrf = rh.get("x-csrf-token")
    if not csrf:
        raise RuntimeError(f"no csrf {status} {body[:100]!r}")
    headers["x-csrf-token"] = csrf

    png = PORTRAIT.read_bytes()
    url = (
        "https://data.roblox.com/Data/Upload.ashx"
        "?assetTypeId=13&name=RamboDialoguePortrait&description=RamboFaceIcon&ispublic=false"
    )
    status, rh, body = http(
        "POST",
        url,
        {**headers, "content-type": "image/png"},
        png,
    )
    text = body.decode("utf-8", "ignore")
    print("upload status", status, text[:300], file=sys.stderr)
    if status != 200:
        raise RuntimeError(text)
    try:
        return int(text.strip().strip('"'))
    except Exception:
        data = json.loads(text)
        return int(data.get("AssetId") or data.get("assetId"))


def main() -> int:
    cookie = get_cookie()
    print("cookie len", len(cookie), file=sys.stderr)
    asset_id = upload(cookie)
    # For Dec uploads, ImageLabel often needs the image id (asset+1) not the decal id.
    print(asset_id)
    Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\art\export\rambo-portrait-asset-id.txt").write_text(
        str(asset_id), encoding="utf-8"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
