"""Sends llm-gateway a load that rises and falls, for the dashboards.

Usage: KEY=... traffic.py SECONDS
"""
import json
import math
import os
import sys
import threading
import time
import urllib.error
import urllib.request

URL = "http://127.0.0.1:18080/v1/chat/completions"


def ask(key, stream):
    body = {
        "model": "mock-1",
        "stream": stream,
        "messages": [{"role": "user", "content": "Summarise the incident of last night in three lines"}],
    }
    request = urllib.request.Request(
        URL,
        data=json.dumps(body).encode(),
        headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"},
    )
    try:
        urllib.request.urlopen(request, timeout=20).read()
    except (urllib.error.URLError, OSError):
        pass  # Refusals are part of the picture: the gateway counts them.


start = time.time()
sent = 0
while (elapsed := time.time() - start) < float(sys.argv[1]):
    # The limit of the gateway is 10 per second. The peaks go over it.
    rate = 7 + 6 * math.sin(elapsed / 18)
    key = "wrong-key" if sent % 40 == 0 else os.environ["KEY"]
    threading.Thread(target=ask, args=(key, sent % 3 == 0), daemon=True).start()
    sent += 1
    time.sleep(1 / max(rate, 1))
print(f"{sent} requests sent")
