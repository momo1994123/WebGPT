#!/usr/bin/env python3
import os
import plistlib
from pathlib import Path
from urllib.parse import urlparse

root = Path(__file__).resolve().parents[1]
plist_path = root / "WebGPT" / "Info.plist"

start_url = os.environ.get("START_URL", "https://chatgpt.com/").strip()
app_name = os.environ.get("APP_NAME", "WebGPT").strip() or "WebGPT"

parsed = urlparse(start_url)
if parsed.scheme != "https" or not parsed.netloc:
    raise SystemExit(f"START_URL 不是有效的 https 地址: {start_url}")

with plist_path.open("rb") as f:
    data = plistlib.load(f)

data["StartURL"] = start_url
data["CFBundleDisplayName"] = app_name[:30]

with plist_path.open("wb") as f:
    plistlib.dump(data, f, sort_keys=False)

print(f"Configured URL: {start_url}")
print(f"Configured app name: {app_name[:30]}")
