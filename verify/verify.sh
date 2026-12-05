#!/usr/bin/env bash
# verify/verify.sh
# Standalone post-install verification runner.
#
# Usage:
#   bash verify/verify.sh                      # default categories
#   bash verify/verify.sh --category web       # comma-separated categories
#   bash verify/verify.sh --only web,recon     # alias for --category
#   bash verify/verify.sh --list               # print wiring, exit 0 (CI)
#
# Categories in OPTIONAL_CATEGORIES (c2, socialeng) are skipped unless named
# explicitly. Exit status is 1 when any verified tool is ABSENT/PARTIAL/BROKEN.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

for dep in "config/defaults.sh" "config/categories.sh" "lib/log.sh" "lib/state.sh" "lib/verify.sh" "verify/expected_cmds.sh"; do
  if [ -f "${SCRIPT_DIR}/${dep}" ]; then
    # shellcheck disable=SC1090
    source "${SCRIPT_DIR}/${dep}"
  else
    echo -e "\e[1;31m[-] Critical error: Missing dependency ${SCRIPT_DIR}/${dep}\e[0m"
    exit 1
  fi
done

REQUESTED=()
LIST_ONLY=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --category|--only)
      IFS=',' read -r -a REQUESTED <<< "${2:-}"
      shift 2
      ;;
    --list) LIST_ONLY=true; shift ;;
    *) warn "Unknown flag: $1"; shift ;;
  esac
done

_is_optional() {
  local cat="$1" c
  for c in "${OPTIONAL_CATEGORIES[@]:-}"; do
    [ "$c" = "$cat" ] && return 0
  done
  return 1
}

_selected() {
  # _selected <category> -> 0 when it should be verified
  local cat="$1" r
  if [ "${#REQUESTED[@]}" -gt 0 ]; then
    for r in "${REQUESTED[@]}"; do
      [ "$r" = "$cat" ] && return 0
    done
    return 1
  fi
  _is_optional "$cat" && return 1
  return 0
}

if [ "${LIST_ONLY}" = true ]; then
  for tool in "${EXPECTED_CMDS[@]}"; do
    cat="${CMD_CATEGORY[$tool]-unknown}"
    check="$(state_check_spec "$tool")"
    [ -z "$check" ] && check="<presence>"
    printf '%s\t%s\t%s\n' "$tool" "$cat" "$check"
  done
  exit 0
fi

banner "System Tool Verification Suite"

if [ "${#REQUESTED[@]}" -gt 0 ]; then
  log "Categories: ${REQUESTED[*]}"
else
  log "Categories: default set (optional categories skipped)"
fi

TO_VERIFY=()
for tool in "${EXPECTED_CMDS[@]}"; do
  cat="${CMD_CATEGORY[$tool]-unknown}"
  if _selected "$cat"; then
    TO_VERIFY+=("$tool")
  else
    verify_skip "$tool" "category ${cat}"
  fi
done

log "Probing ${#TO_VERIFY[@]} command(s)..."
if [ ${#TO_VERIFY[@]} -gt 0 ]; then
  verify_all "${TO_VERIFY[@]}"
else
  warn "No expected tools map to the selected categories."
fi
print_missing_report

if verify_failed; then
  err "Verification failed: $(( ${#MISSING_CMDS[@]} + ${#FAILED_CMDS[@]} )) command(s) not usable."
fi

log "All verified CTF tools are present and usable."
exit 0
