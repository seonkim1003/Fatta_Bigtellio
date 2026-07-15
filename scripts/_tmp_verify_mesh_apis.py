"""Verify Mesh/Image APIs are enabled for Fatecellio universe."""
from __future__ import annotations

import base64
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

UNIVERSE_ID = 10504649775
COOKIE_FILE = Path(os.environ["LOCALAPPDATA"]) / "Roblox" / "LocalStorage" / "RobloxCookies.dat"


def get_cookie() -> str:
    import win32crypt  # type: ignore

    data = json.loads(COOKIE_FILE.read_text(encoding="utf-8"))
    blob = base64.b64decode(data["CookiesData"])
    plain = win32crypt.CryptUnprotectData(blob, None, None, None, 0)[1].decode("utf-8", "ignore")
    m = re.search(r"(_\|WARNING:-DO-NOT-SHARE-THIS[^\s;\"']+)", plain)
    if m:
        return m.group(1)
    raise RuntimeError("no cookie")


def http(method: str, url: str, headers: dict, body: bytes | None = None):
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.status, {k.lower(): v for k, v in resp.headers.items()}, resp.read()
    except urllib.error.HTTPError as e:
        return e.code, {k.lower(): v for k, v in e.headers.items()}, e.read()


def main() -> int:
    cookie = get_cookie()
    headers = {
        "cookie": f".ROBLOSECURITY={cookie}",
        "user-agent": "RobloxStudio/WinInet",
        "referer": "https://create.roblox.com/",
    }
    url = f"https://develop.roblox.com/v1/universes/{UNIVERSE_ID}/configuration"
    st, _rh, body = http("GET", url, headers)
    data = json.loads(body.decode("utf-8", "ignore"))
    allowed = data.get("isMeshTextureApiAccessAllowed")
    print(json.dumps({"status": st, "isMeshTextureApiAccessAllowed": allowed}, indent=2))
    return 0 if allowed is True else 1


if __name__ == "__main__":
    raise SystemExit(main())
