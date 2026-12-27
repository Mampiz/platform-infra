#!/usr/bin/env bash
# Gives the platform four minutes of work and photographs it into shots/.
# Usage: KUBE_CONTEXT=kind-platform docs/assets/capture/capture.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
cd "${here}/../../../scripts" && source ./lib.sh
cd ..
export SHOTS="${PWD}/shots"
mkdir -p "${SHOTS}"
trap 'kill $(jobs -p) 2>/dev/null || true' EXIT

python3 -m venv "${RUNNER_TEMP:-/tmp}/capture"
# shellcheck disable=SC1091
source "${RUNNER_TEMP:-/tmp}/capture/bin/activate"
pip install -q playwright==1.56.0
playwright install --with-deps chromium >/dev/null &
browser=$!

k -n argocd port-forward svc/argocd-server 18443:80 >/dev/null 2>&1 &
k -n monitoring port-forward svc/grafana 13000:80 >/dev/null 2>&1 &
gateway="$(k -n llm-gateway get pods -l 'app.kubernetes.io/name=llm-gateway,!app.kubernetes.io/component' \
  --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}')"
k -n llm-gateway port-forward "pod/${gateway}" 18080:8080 >/dev/null 2>&1 &

KEY="$(k -n llm-gateway get secret llm-gateway-credentials -o jsonpath='{.data.GATEWAY_API_KEYS}' | base64 -d | cut -d, -f1 | cut -d: -f2-)"
export KEY
python3 "${here}/traffic.py" 240 &
traffic=$!
scripts/scale-test.sh 60 >/dev/null
wait "${browser}" "${traffic}"

ARGOCD_PASSWORD="$(k -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
GRAFANA_PASSWORD="$(k -n monitoring get secret grafana-admin -o jsonpath='{.data.password}' | base64 -d)"
export ARGOCD_PASSWORD GRAFANA_PASSWORD
python3 "${here}/shoot.py"
ls -l "${SHOTS}"
