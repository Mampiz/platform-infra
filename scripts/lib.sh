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

# check SECONDS DESCRIPTION COMMAND...: like retry, but a failure is recorded and
# the script goes on, so one run shows everything that is wrong.
FAILED=0
check() {
  local seconds="$1" what="$2"; shift 2
  if retry "${seconds}" "$@"; then pass "${what}"; else
    printf '  FAIL  %s\n' "${what}" >&2
    FAILED=$((FAILED + 1))
  fi
}
