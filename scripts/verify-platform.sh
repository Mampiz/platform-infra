#!/usr/bin/env bash
# Proves that the platform works, not only that its pods are running. The same
# checks run on kind and on EKS.
# Usage: KUBE_CONTEXT=kind-platform scripts/verify-platform.sh
set -euo pipefail
cd "$(dirname "$0")" && source ./lib.sh

proxy() { k get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }

step "1. webapp-operator turns a WebApp into a running service"
exists() { k -n idp-apps get "$1" "$2" >/dev/null 2>&1; }
hello() { proxy idp-apps hello-service:8080 "" 2>/dev/null | grep -q 'Welcome to nginx'; }
check 120 "hello answers through the Service the operator created" hello
check 10 "it has an autoscaler" exists hpa hello-autoscaler
check 10 "it has a disruption budget" exists pdb hello-pdb

step "2. The IDP status API sees it"
listed() { proxy idp-system status-api:8081 api/webapps 2>/dev/null | grep -q '"hello"'; }
check 60 "status-api lists hello" listed

step "3. llm-gateway answers, with the key from the secret store"
key="$(k -n llm-gateway get secret llm-gateway-credentials -o jsonpath='{.data.GATEWAY_API_KEYS}' | base64 -d | cut -d, -f1 | cut -d: -f2-)"
# The chart (1.0.1) gives its Redis the same labels it selects the gateway by, so
# a port-forward to the Service can land on Redis. Name a gateway pod instead.
gateway="$(k -n llm-gateway get pods -l 'app.kubernetes.io/name=llm-gateway,!app.kubernetes.io/component' \
  --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}')"
k -n llm-gateway port-forward "pod/${gateway}" 18080:8080 >/dev/null 2>&1 &
forward=$!
trap 'kill "${forward}" 2>/dev/null || true' EXIT
body='{"model":"mock-1","messages":[{"role":"user","content":"ping"}]}'
# ask KEY STATUS: does a completion with this key end in this HTTP status?
ask() {
  [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 -H "Authorization: Bearer $1" \
    -H 'Content-Type: application/json' -d "${body}" http://127.0.0.1:18080/v1/chat/completions)" = "$2" ]
}
check 30 "a valid key gets a completion" ask "${key}" 200
check 10 "a wrong key gets 401" ask wrong-key 401

step "4. provenance-gate decides what runs in a governed namespace"
# A server-side dry run goes through admission and creates nothing.
pod() {
  k apply --dry-run=server -f - 2>&1 <<MANIFEST
apiVersion: v1
kind: Pod
metadata:
  name: provenance-check
  namespace: governed
  labels:
    app: signed-release
spec:
  containers:
    - name: main
      image: $1
MANIFEST
}
SIGNED=ghcr.io/mampiz/provenance-gate@sha256:e246c4c3d688d6f468368b8b5e996bdff3d4ba67722275038e8c50488c19c722
UNSIGNED=ghcr.io/mampiz/provenance-gate-unsigned@sha256:b8f49107dc80ba648e2389ce585f0f5bcb63126ea5b9123b1ec30982598f59b0
# failurePolicy is Ignore, so until the webhook answers everything is admitted.
# The refusal goes first: it can only come from the webhook.
# kubectl exits with an error on a refusal, hence the "|| true".
refused() { answer="$(pod "${UNSIGNED}" || true)"; [[ "${answer}" == *"no SLSA provenance"* ]]; }
admitted() { [[ "$(pod "${SIGNED}" || true)" == *"created (server dry run)"* ]]; }
check 90 "an image without provenance is refused" refused
check 30 "an image built by the trusted workflow is admitted" admitted
echo "        ${answer##*denied the request: }"

step "5. Prometheus scrapes the platform"
query() { proxy monitoring monitoring-prometheus:9090 "api/v1/query?query=$1" 2>/dev/null; }
scraped() { query "up%7Bjob%3D%22$1%22%7D%3D%3D1" | grep -q '"value"'; }
check 120 "llm-gateway is up" scraped llm-gateway
check 60 "webapp-operator is up" scraped webapp-operator-controller-manager-metrics-service
check 60 "argo cd is up" scraped argocd-application-controller-metrics

echo
if [ "${FAILED}" -gt 0 ]; then
  echo "jobs Prometheus knows: $(query up | grep -o '"job":"[^"]*"' | cut -d'"' -f4 | sort -u | tr '\n' ' ')" >&2
  echo "${FAILED} checks failed on ${KUBE_CONTEXT}" >&2
  exit 1
fi
echo "platform verified on ${KUBE_CONTEXT}"
