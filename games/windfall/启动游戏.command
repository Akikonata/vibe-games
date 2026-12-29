#!/bin/zsh
cd -- "${0:A:h}" || exit 1
exec python3 - <<'PY'
import http.server
import webbrowser
import urllib.request
from pathlib import Path

# Browser storage is scoped to the origin, including its port.
url = "http://127.0.0.1:4188/"
try:
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 4188), http.server.SimpleHTTPRequestHandler)
except OSError:
    try:
        with urllib.request.urlopen(url, timeout=2) as response:
            if response.read(65536) == Path("index.html").read_bytes():
                webbrowser.open(url)
                raise SystemExit(0)
    except OSError:
        pass
    raise SystemExit("端口 4188 已被其他程序使用。释放端口后再打开游戏，以便继续使用原存档。")
with server:
    print(f"逐风遗迹 · {url}\n游戏运行中，请保留此窗口。按 Control+C 停止。", flush=True)
    webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
PY
