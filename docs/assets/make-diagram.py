#!/usr/bin/env python3
"""Draws architecture-light.svg and architecture-dark.svg.

One drawing and two palettes, because GitHub shows the README in both themes.
The logos are from Simple Icons (CC0).
"""
import re
from pathlib import Path

HERE = Path(__file__).parent
THEMES = {
    "light": dict(bg="#ffffff", ink="#1f2328", soft="#59636e", card="#ffffff", line="#d1d9e0", zone="#f6f8fa",
                  aws="#bc4c00", tf="#7b42bc", argo="#d1481f", k8s="#326ce5", k8szone="#eef4ff"),
    "dark": dict(bg="#0d1117", ink="#f0f6fc", soft="#9198a1", card="#151b23", line="#3d444d", zone="#10151c",
                 aws="#f0a35e", tf="#b48aef", argo="#ff8a65", k8s="#79a7ff", k8szone="#111a2b"),
}
FONT = "-apple-system,BlinkMacSystemFont,'Segoe UI','Noto Sans',Helvetica,Arial,sans-serif"


def draw(c):
    out = []

    def text(x, y, words, size=13, color="ink", weight=400, anchor="start"):
        out.append(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{c[color]}" '
                   f'text-anchor="{anchor}">{words}</text>')

    def rect(x, y, w, h, fill="card", stroke="line", dash="", radius=10, width=1.2):
        dashes = f' stroke-dasharray="{dash}"' if dash else ""
        out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{radius}" fill="{c[fill]}" '
                   f'stroke="{c[stroke]}" stroke-width="{width}"{dashes}/>')

    def icon(name, x, y, size, color):
        path = re.search(r'<path d="([^"]+)"', (HERE / "icons" / f"{name}.svg").read_text()).group(1)
        out.append(f'<path transform="translate({x} {y}) scale({size / 24})" fill="{c[color]}" d="{path}"/>')

    def card(x, y, w, h, title, detail, logo=None, color="ink"):
        rect(x, y, w, h)
        left = x + 14
        if logo:
            icon(logo, x + 14, y + h / 2 - 11, 22, color)
            left = x + 48
        lines = detail if isinstance(detail, list) else [detail]
        top = y + h / 2 - 8 * len(lines) + 4
        text(left, top, title, 14, weight=600)
        for i, line in enumerate(lines):
            text(left, top + 18 + 16 * i, line, 12, "soft")

    def arrow(points, color, label=None, at=None, anchor="middle", dash=""):
        path = "M" + " L".join(f"{x} {y}" for x, y in points)
        dashes = f' stroke-dasharray="{dash}"' if dash else ""
        out.append(f'<path d="{path}" fill="none" stroke="{c[color]}" stroke-width="2"{dashes} '
                   f'marker-end="url(#{color})"/>')
        if label:
            text(*at, label, 12, color, 600, anchor)

    # Where things come from
    text(24, 44, "SOURCE", 11, "soft", 700)
    rect(24, 58, 236, 300, "zone")
    icon("github", 40, 74, 20, "ink")
    text(70, 89, "platform-infra", 14, weight=600)
    card(40, 112, 204, 104, "infra/", ["What exists before", "the cluster"], "terraform", "tf")
    card(40, 238, 204, 104, "gitops/", ["Everything inside", "the cluster"], "argo", "argo")
    card(24, 388, 236, 84, "GitHub Actions", ["Tests all of it on kind,", "plans on AWS, never applies"], "githubactions", "k8s")

    # AWS
    rect(420, 58, 756, 566, "zone", "aws", "6 5", 14, 1.6)
    icon("amazonwebservices", 438, 70, 26, "aws")
    text(474, 89, "AWS account", 14, "aws", 700)
    text(1158, 89, "created by Terraform, destroyed after each session", 12, "soft", anchor="end")

    # The cluster
    rect(440, 108, 716, 380, "k8szone", "k8s", "", 12, 1.6)
    icon("kubernetes", 456, 121, 22, "k8s")
    text(488, 138, "EKS", 14, "k8s", 700)
    text(522, 138, "private subnets, managed nodes", 12, "soft")
    rect(456, 158, 132, 314, "card", "argo", "", 10, 1.6)
    icon("argo", 501, 236, 42, "argo")
    text(522, 304, "Argo CD", 15, weight=700, anchor="middle")
    text(522, 326, "installs, updates", 12, "soft", anchor="middle")
    text(522, 342, "and repairs", 12, "soft", anchor="middle")

    rows = [
        ("WORKLOADS", [("WebApp resources", "what a developer writes: image, port, limits", None, "ink")]),
        ("PLATFORM", [("webapp-operator", "runs the WebApps", None, "ink"),
                      ("llm-gateway", "one API, many LLMs", None, "ink"),
                      ("IDP services", "create and report", "backstage", "k8s")]),
        ("OBSERVE", [("Prometheus", "metrics", "prometheus", "argo"),
                     ("Grafana", "dashboards", "grafana", "aws"),
                     ("metrics-server", "for autoscaling", None, "ink")]),
        ("GUARD", [("external-secrets", "no stored keys", None, "ink"),
                   ("provenance-gate", "checks image origin", None, "ink"),
                   ("cert-manager", "webhook certificates", None, "ink")]),
    ]
    for i, (name, cards) in enumerate(rows):
        y = 158 + i * 80
        text(630, y + 12, name, 10, "soft", 700)
        gap, total = 10, 510
        width = (total - gap * (len(cards) - 1)) / len(cards)
        for j, (title, detail, logo, color) in enumerate(cards):
            card(630 + j * (width + gap), y + 18, width, 52, title, detail, logo, color)
        arrow([(588, y + 44), (622, y + 44)], "argo")

    # What Terraform creates around it
    around = [("IAM roles", "one per workload"), ("Secrets Manager", "values set outside Git"),
              ("VPC", "one NAT gateway"), ("KMS and S3", "encryption, state")]
    for i, (title, detail) in enumerate(around):
        card(440 + i * 181, 548, 173, 58, title, detail)

    arrow([(244, 164), (412, 164)], "tf", "terraform apply", (340, 152))
    text(340, 184, "run by a person", 12, "soft", anchor="middle")
    arrow([(244, 290), (448, 290)], "argo", "pulls every change", (340, 278))
    arrow([(260, 430), (412, 430)], "k8s", "plan only", (340, 418), dash="5 4")
    text(340, 450, "credentials expire", 12, "soft", anchor="middle")
    # external-secrets is the first card of the last row, above Secrets Manager.
    arrow([(711, 468), (711, 540)], "aws")
    text(725, 522, "read with an IAM role", 12, "aws", 600)

    markers = "".join(
        f'<marker id="{k}" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto">'
        f'<path d="M0 0L10 5L0 10z" fill="{c[k]}"/></marker>' for k in ("tf", "argo", "k8s", "aws"))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 648" font-family="{FONT}">'
            f'<defs>{markers}</defs><rect width="1200" height="648" fill="{c["bg"]}"/>' + "".join(out) + "</svg>\n")


for theme, colors in THEMES.items():
    (HERE / f"architecture-{theme}.svg").write_text(draw(colors))
