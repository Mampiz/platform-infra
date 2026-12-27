"""Sends llm-gateway a load that rises and falls, for the dashboards.

Usage: KUBE_CONTEXT=... KEY=... traffic.py SECONDS
"""
import collections
import http.client
import json
import math
import os
import signal
import subprocess
import sys
import threading
import time
import urllib.error
import urllib.request

seconds = float(sys.argv[1])
URL = "http://127.0.0.1:18080/v1/chat/completions"
KUBECTL = ["kubectl", "--context", os.environ["KUBE_CONTEXT"], "-n", "llm-gateway"]
answers = collections.Counter()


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
        with urllib.request.urlopen(request, timeout=20) as response:
            response.read()
            answers[response.status] += 1
    except urllib.error.HTTPError as error:
        answers[error.code] += 1  # A refusal is part of the picture.
    except (OSError, http.client.HTTPException, ValueError):
        answers["no connection"] += 1


def forward():
    # The labels of the Service also match Redis in chart 1.0.1, so name a gateway pod.
    pod = subprocess.run(
        [*KUBECTL, "get", "pods", "-l", "app.kubernetes.io/name=llm-gateway,!app.kubernetes.io/component",
         "--field-selector=status.phase=Running", "-o", "jsonpath={.items[0].metadata.name}"],
        capture_output=True, text=True, check=True).stdout
    return subprocess.Popen([*KUBECTL, "port-forward", f"pod/{pod}", "18080:8080"], stdout=subprocess.DEVNULL)


signal.signal(signal.SIGTERM, lambda *_: sys.exit())
tunnel = forward()
start = report = time.time()
sent = 0
try:
    time.sleep(2)
    while (elapsed := time.time() - start) < seconds:
        if tunnel.poll() is not None:  # kubectl gives up when a connection breaks.
            answers["tunnel opened again"] += 1
            tunnel = forward()
            time.sleep(1)
        # The limit of the gateway is 10 per second. The peaks go over it.
        rate = 9 + 7 * math.sin(elapsed / 18)
        key = "wrong-key" if sent % 40 == 0 else os.environ["KEY"]
        threading.Thread(target=ask, args=(key, sent % 3 == 0), daemon=True).start()
        sent += 1
        time.sleep(1 / rate)
        if time.time() - report > 60:
            report = time.time()
            print(f"{sent} requests sent, answers: {dict(answers)}", flush=True)
finally:
    tunnel.terminate()
    print(f"{sent} requests sent, answers: {dict(answers)}", flush=True)
