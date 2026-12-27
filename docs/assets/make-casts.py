#!/usr/bin/env python3
"""Turn the log of a platform-e2e run into the two recordings of the README.

Usage: gh run view RUN_ID --log > run.log && docs/assets/make-casts.py run.log

Every event keeps the moment it really happened at. Rendering with
--idle-time-limit shortens the waits; the elapsed seconds on screen are real.
"""
import json
import re
import sys
from datetime import datetime
from pathlib import Path

HERE = Path(__file__).parent
WAVES = [
    ("0", ["cert-manager", "external-secrets", "metrics-server"]),
    ("1", ["secret-store"]),
    ("2", ["monitoring"]),
    ("3", ["provenance-gate", "webapp-operator"]),
    ("4", ["idp", "llm-gateway"]),
    ("5", ["workloads"]),
]
GREEN, YELLOW, RED, DIM, BOLD, OFF = ("\x1b[32m", "\x1b[33m", "\x1b[31m", "\x1b[2m", "\x1b[1m", "\x1b[0m")


def read(path):
    """Yield (step, seconds, text) for every line of the log."""
    first = None
    for line in open(path, encoding="utf-8-sig"):
        parts = line.rstrip("\n").split("\t", 2)
        if len(parts) < 3:
            continue
        match = re.match(r"\ufeff?(\S+)Z ?(.*)", parts[2])
        if not match:
            continue
        try:
            when = datetime.fromisoformat(match[1][:26])
        except ValueError:
            continue
        first = first or when
        yield parts[1], (when - first).total_seconds(), re.sub(r"\x1b\[[0-9;]*m", "", match[2])


def write(name, width, height, events):
    start = events[0][0]
    with open(HERE / f"{name}.cast", "w") as out:
        out.write(json.dumps({"version": 2, "width": width, "height": height}) + "\n")
        for when, text in events:
            out.write(json.dumps([round(when - start, 3), "o", text]) + "\n")


def table(elapsed, states):
    lines = [f"{BOLD}$ scripts/wait-apps.sh{OFF}   {DIM}{elapsed}s since the root Application{OFF}", ""]
    for wave, apps in WAVES:
        for index, app in enumerate(apps):
            sync, health = states.get(app, ("", ""))
            if health == "Healthy" and sync == "Synced":
                mark = f"{GREEN}Synced  Healthy{OFF}"
            elif sync or health:
                mark = f"{YELLOW}{sync or 'Unknown'}  {health or 'Unknown'}{OFF}"
            else:
                mark = f"{DIM}waiting for the previous wave{OFF}"
            label = f"wave {wave}" if index == 0 else ""
            lines.append(f"  {DIM}{label:<8}{OFF}{app:<18}{mark}")
    return "\r\n".join(lines)


def bootstrap(log):
    events, states, elapsed, when = [], {}, None, 0.0
    # Argo CD reports Healthy before an application is synced for the first
    # time, so a snapshot is only drawn once all of its lines were read.
    for step, when, text in log:
        if step != "Wait for every application":
            continue
        head = re.fullmatch(r"\s*(\d+)s", text)
        row = re.fullmatch(r"(\S+)\s*(Synced|OutOfSync|Unknown)?\s*(Healthy|Progressing|Degraded|Missing|Unknown)?\s*", text)
        done = re.match(r"all (\d+) applications", text)
        if head or done:
            if elapsed is not None:
                events.append((shown, "\x1b[2J\x1b[H" + table(elapsed, states)))
            if done:
                events.append((when, f"\r\n\r\n{GREEN}{text}{OFF}\r\n"))
                break
            elapsed, states, shown = head[1], {}, when
        elif row and elapsed is not None:
            states[row[1]] = (row[2] or "", row[3] or "")
    write("bootstrap", 72, 15, events)


def verify(log):
    events = []
    for step, when, text in log:
        if step not in ("Verify the platform", "Drift is reverted"):
            continue
        if text.startswith("##[group]Run "):
            events.append((when, f"{BOLD}$ {text[len('##[group]Run '):]}{OFF}\r\n"))
        elif re.match(r"\s+PASS", text):
            events.append((when, text.replace("PASS", f"{GREEN}PASS{OFF}") + "\r\n"))
        elif re.match(r"\s+FAIL", text):
            events.append((when, text.replace("FAIL", f"{RED}FAIL{OFF}") + "\r\n"))
        elif re.match(r"\d\. ", text):
            events.append((when, f"{text}\r\n"))
        elif "platform verified" in text:
            events.append((when, f"{GREEN}{text}{OFF}\r\n\r\n"))
    write("verify", 78, sum(text.count("\n") for _, text in events) + 1, events)


if __name__ == "__main__":
    lines = list(read(sys.argv[1]))
    bootstrap(lines)
    verify(lines)
