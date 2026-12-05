#!/usr/bin/env bash
# lib/state.sh
# Install-state ledger.
#
# One record per tool under ${STATE_DIR}/<tool>.state. Records are written by
# ensure_cmd / ensure_artifact / ensure_dir (lib/pkg.sh) on every attempt and
# read back by verify/. Format is KEY=VALUE, one per line, values never contain
# newlines. Writes are atomic (temp file + rename).
#
# Four states, per requirement:
#   ABSENT  no binary, no artifact dir, no record
#   PARTIAL artifact dir/venv exists but the binary is missing, or the last
#           recorded attempt did not complete
#   BROKEN  binary exists but its probe fails, crashes, or times out
#   OK      binary exists and its probe succeeds (or presence-only is set)

STATE_DIR="${STATE_DIR:-${INSTALLER_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}/.state}"
STATE_PROBE_TIMEOUT="${STATE_PROBE_TIMEOUT:-5}"
STATE_STATUSES=(ABSENT PARTIAL BROKEN OK)

# Modules probe tools during install, before verify/ is sourced. Load the
# curated probe map so install-time probes match verification-time probes.
if ! declare -p CMD_CHECKS >/dev/null 2>&1; then
  STATE_REPO_ROOT="${INSTALLER_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
  if [ -f "${STATE_REPO_ROOT}/verify/expected_cmds.sh" ]; then
    # shellcheck disable=SC1091
    source "${STATE_REPO_ROOT}/verify/expected_cmds.sh"
  fi
fi

# One run id per process tree so records from a single install are groupable.
INSTALL_RUN_ID="${INSTALL_RUN_ID:-$(date -u +%Y%m%dT%H%M%SZ)-$$}"
export INSTALL_RUN_ID

_state_warn() {
  if declare -F warn >/dev/null 2>&1; then warn "$*"; else printf '[!] %s\n' "$*" >&2; fi
}

state_slug() { printf '%s' "$1" | tr '/: ' '___'; }
state_path() { printf '%s/%s.state' "${STATE_DIR}" "$(state_slug "$1")"; }

state_init() { mkdir -p "${STATE_DIR}" 2>/dev/null; }

# state_write <tool> <status> <method> <exit> [artifact_dir] [note] [version]
state_write() {
  local tool="$1" status="$2" method="${3:-unknown}" rc="${4:-0}"
  local artifact="${5:-}" note="${6:-}" version="${7:-}"
  local f tmp

  state_init || { _state_warn "state: cannot create ${STATE_DIR}"; return 0; }
  f="$(state_path "$tool")"
  tmp="${f}.tmp.$$"

  {
    printf 'tool=%s\n' "$tool"
    printf 'status=%s\n' "$status"
    printf 'method=%s\n' "$method"
    printf 'last_exit=%s\n' "$rc"
    printf 'timestamp=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'epoch=%s\n' "$(date -u +%s)"
    printf 'artifact_dir=%s\n' "$artifact"
    printf 'version=%s\n' "${version//$'\n'/ }"
    printf 'run_id=%s\n' "${INSTALL_RUN_ID}"
    printf 'note=%s\n' "${note//$'\n'/ }"
  } >"${tmp}" 2>/dev/null && mv -f "${tmp}" "${f}" 2>/dev/null \
    || { rm -f "${tmp}" 2>/dev/null; _state_warn "state: cannot write ${f}"; }
}

# state_get <tool> <key> -> value on stdout, non-zero when absent.
state_get() {
  local tool="$1" key="$2" f value=""
  f="$(state_path "$tool")"
  [ -f "$f" ] || return 1
  value="$(grep -m1 "^${key}=" "$f" 2>/dev/null)" || return 1
  [ -n "$value" ] || return 1
  printf '%s' "${value#*=}"
}

state_status() {
  local s
  s="$(state_get "$1" status 2>/dev/null)" || { printf 'ABSENT'; return 0; }
  printf '%s' "${s:-ABSENT}"
}

state_has_record() { [ -f "$(state_path "$1")" ]; }

# Resolve the probe argv for a tool into _STATE_CHECK_ARGS.
# Returns 0 when a probe should run, 1 when the tool is presence-only.
_STATE_CHECK_ARGS=()
state_resolve_check() {
  local tool="$1" spec
  spec="$(state_check_spec "$tool")"
  _STATE_CHECK_ARGS=()
  [ -n "$spec" ] || return 1
  read -r -a _STATE_CHECK_ARGS <<<"${spec}"
  return 0
}

# CMD_CHECKS is defined in verify/expected_cmds.sh. Missing key => --version.
# An explicit empty value => presence-only (never invoke the binary).
state_check_spec() {
  local tool="$1" spec=""
  if declare -p CMD_CHECKS >/dev/null 2>&1; then
    spec="${CMD_CHECKS[$tool]-__UNSET__}"
    [ "$spec" = "__UNSET__" ] && spec="--version"
  else
    spec="--version"
  fi
  printf '%s' "$spec"
}

# state_probe <tool> -> ABSENT|OK|BROKEN on stdout.
state_probe() {
  local tool="$1" bin rc

  if ! bin="$(command -v "$tool" 2>/dev/null)"; then
    printf 'ABSENT'
    return 0
  fi
  if [ ! -x "$bin" ]; then
    printf 'BROKEN'
    return 0
  fi
  if state_resolve_check "$tool"; then
    timeout "${STATE_PROBE_TIMEOUT}" "$bin" "${_STATE_CHECK_ARGS[@]}" </dev/null >/dev/null 2>&1
    rc=$?
    if [ "$rc" -ne 0 ]; then
      printf 'BROKEN'
      return 0
    fi
  fi
  printf 'OK'
}

# state_probe_detail <tool> -> "STATUS<TAB>reason"
state_probe_detail() {
  local tool="$1" status reason=""
  status="$(state_probe "$tool")"
  case "$status" in
    ABSENT) reason="not in PATH" ;;
    BROKEN)
      if state_resolve_check "$tool"; then
        reason="probe failed: $(state_check_spec "$tool")"
      else
        reason="binary not executable"
      fi
      ;;
    OK)
      if state_resolve_check "$tool"; then
        reason="probe ok: $(state_check_spec "$tool")"
      else
        reason="presence only"
      fi
      ;;
  esac
  printf '%s\t%s' "$status" "$reason"
}

# Best-effort version string from the probe output.
state_capture_version() {
  local tool="$1" bin out
  bin="$(command -v "$tool" 2>/dev/null)" || return 0
  state_resolve_check "$tool" || return 0
  out="$(timeout "${STATE_PROBE_TIMEOUT}" "$bin" "${_STATE_CHECK_ARGS[@]}" </dev/null 2>&1 | head -1)"
  printf '%s' "${out:0:120}"
}

# Record a live probe result without pretending an install happened.
state_record_probe() {
  local tool="$1" artifact="${2:-}" status version
  status="$(state_probe "$tool")"
  version=""
  [ "$status" = "OK" ] && version="$(state_capture_version "$tool")"
  state_write "$tool" "$status" probe 0 "$artifact" "" "$version"
  printf '%s' "$status"
}
