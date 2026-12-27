"""Photographs Argo CD and Grafana. Called by capture.sh, which opens the ports."""
import json
import os
import urllib.request
from pathlib import Path

from playwright.sync_api import sync_playwright

ARGOCD = "http://127.0.0.1:18443"
GRAFANA = "http://127.0.0.1:13000"
SHOTS = Path(os.environ["SHOTS"])


def argocd_token():
    request = urllib.request.Request(
        f"{ARGOCD}/api/v1/session",
        data=json.dumps({"username": "admin", "password": os.environ["ARGOCD_PASSWORD"]}).encode(),
        headers={"Content-Type": "application/json"},
    )
    return json.load(urllib.request.urlopen(request))["token"]


def shoot(page, name, url, wait, size, settle=4000):
    page.set_viewport_size({"width": size[0], "height": size[1]})
    try:
        page.goto(url, wait_until="domcontentloaded")
        page.wait_for_selector(wait, timeout=45000)
        page.wait_for_timeout(settle)
    except Exception as error:  # Keep the picture: it shows what went wrong.
        print(f"{name}: {error}")
    page.screenshot(path=SHOTS / f"{name}.png")
    print(name, page.url)


with sync_playwright() as playwright:
    browser = playwright.chromium.launch()

    argocd = browser.new_context(device_scale_factor=2, color_scheme="dark")
    argocd.add_cookies([{"name": "argocd.token", "value": argocd_token(), "url": ARGOCD}])
    preferences = {"version": 99, "theme": "dark", "hideSidebar": True, "appList": {"view": "tiles", "hideFilters": True}}
    argocd.add_init_script(
        f"if (!localStorage.getItem('view_preferences')) localStorage.setItem('view_preferences', {json.dumps(json.dumps(preferences))})"
    )
    page = argocd.new_page()
    shoot(page, "argocd-applications", f"{ARGOCD}/applications?view=tiles", ".applications-tiles", (1500, 1000))
    tree = ".application-resource-tree__node"
    shoot(page, "argocd-platform", f"{ARGOCD}/applications/argocd/platform?view=tree", tree, (1500, 1000))
    shoot(page, "argocd-workloads", f"{ARGOCD}/applications/argocd/workloads?view=tree", tree, (1500, 700))
    shoot(page, "argocd-llm-gateway", f"{ARGOCD}/applications/argocd/llm-gateway?view=tree", tree, (1700, 1000))

    grafana = browser.new_context(device_scale_factor=2, color_scheme="dark")
    page = grafana.new_page()
    login = page.request.post(f"{GRAFANA}/login", data={"user": "admin", "password": os.environ["GRAFANA_PASSWORD"]})
    print("grafana login", login.status)
    recent = "from=now-6m&to=now&kiosk&theme=dark"
    panel = "[data-testid*='data-testid Panel header']"
    shoot(page, "grafana-llm-gateway", f"{GRAFANA}/d/llm-gateway?{recent}", panel, (1500, 1130), 9000)
    shoot(page, "grafana-webapp-operator", f"{GRAFANA}/d/webapp-operator?{recent}", panel, (1500, 940), 9000)
    found = page.request.get(f"{GRAFANA}/api/search?query=Compute%20Resources%20%2F%20Cluster").json()
    if found:
        shoot(page, "grafana-cluster", f"{GRAFANA}{found[0]['url']}?{recent}", panel, (1500, 1100), 9000)
    browser.close()
