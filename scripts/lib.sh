# Shared by the scripts in this directory. Source it, do not run it.
# KUBE_CONTEXT is mandatory: no script here acts on whatever cluster kubectl
# happens to point at.
: "${KUBE_CONTEXT:?set KUBE_CONTEXT, for example kind-platform}"

k() { kubectl --context "${KUBE_CONTEXT}" "$@"; }
step() { printf '\n%s\n' "$*"; }
pass() { printf '  PASS  %s\n' "$*"; }
fail() { printf '  FAIL  %s\n' "$*" >&2; exit 1; }

# retry SECONDS COMMAND...: run it until it succeeds or the time is over.
retry() {
  local deadline=$((SECONDS + $1)); shift
  until "$@"; do
    [ "${SECONDS}" -lt "${deadline}" ] || return 1
    sleep 3
  done
}
