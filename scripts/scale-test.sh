#!/usr/bin/env bash
# Creates many WebApps at once and reads from Prometheus how the operator copes.
# It measures the operator as deployed: in the cluster, with its webhooks in the
# path and Argo CD running. The WebApps ask for zero pods, so the result is about
# the controller and not about how many pods the nodes can hold.
# Usage: KUBE_CONTEXT=platform-dev scripts/scale-test.sh 250
set -euo pipefail
cd "$(dirname "$0")" && source ./lib.sh
COUNT="${1:-100}"
NS=scale-test

cleanup() { k delete namespace "${NS}" --ignore-not-found --wait=false >/dev/null; }
trap cleanup EXIT

# query PROMQL: the first value, or "none"
query() {
  k get --raw "/api/v1/namespaces/monitoring/services/monitoring-prometheus:9090/proxy/api/v1/query?query=$(
    python3 -c 'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))' "$1"
  )" | python3 -c 'import sys, json; r = json.load(sys.stdin)["data"]["result"]; print(r[0]["value"][1] if r else "none")'
}

manifests() {
  for i in $(seq "${COUNT}"); do
    cat <<MANIFEST
---
apiVersion: platform.miportfolio.com/v1
kind: WebApp
metadata:
  name: scale-${i}
  namespace: ${NS}
spec:
  image: nginxinc/nginx-unprivileged:1.27-alpine
  replicas: 0
  port: 8080
MANIFEST
  done
}

step "Creating ${COUNT} WebApps"
k create namespace "${NS}" --dry-run=client -o yaml | k apply -f - >/dev/null
start="$(date +%s)"
manifests | k apply -f - >/dev/null
applied="$(date +%s)"

complete() { [ "$(k -n "${NS}" get deploy,svc --no-headers 2>/dev/null | wc -l)" -eq $((COUNT * 2)) ]; }
retry 600 complete || fail "the operator did not create every Deployment and Service in 10 minutes"
done_at="$(date +%s)"

# Two scrapes after the last change, so the rates below include all of it.
sleep 65
# Start a minute early: increase() needs a sample from before the burst, and the
# whole burst fits between two scrapes.
window="$(($(date +%s) - start + 60))s"
# quantile Q HISTOGRAM SELECTOR
quantile() {
  query "histogram_quantile($1, sum by (le) (increase($2_bucket{$3}[${window}])))" | awk '{ printf "%.0f ms", $1 * 1000 }'
}
reconcile() { quantile "$1" controller_runtime_reconcile_time_seconds 'controller="webapp"'; }

step "Result"
nodes="$(k get nodes --no-headers | wc -l)"
printf '  nodes                       %s\n' "${nodes}"
printf '  WebApps                     %s\n' "${COUNT}"
printf '  accepted by the API in      %ss, webhooks included\n' "$((applied - start))"
printf '  every child object after    %ss\n' "$((done_at - start))"
printf '  reconcile p50               %s\n' "$(reconcile 0.5)"
printf '  reconcile p95               %s\n' "$(reconcile 0.95)"
printf '  wait in the queue, p95      %s\n' "$(quantile 0.95 workqueue_queue_duration_seconds 'name="webapp"')"
printf '  manager memory              %s\n' "$(query 'process_resident_memory_bytes{job="webapp-operator-controller-manager-metrics-service"}' | awk '{ printf "%.0f MB", $1 / 1e6 }')"
