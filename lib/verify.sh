#!/usr/bin/env bash
# lib/verify.sh
# 4-state verification runner and reporting.
#
# State is read live (never from the ledger alone), so a stale record cannot
# make a missing tool look installed. Each probe result is written back to the
# ledger for downstream tooling.

PASSED_CMDS=0
PRESENCE_OK=0
MISSING_CMDS=()
FAILED_CMDS=()
SKIPPED_CMDS=()

verify_tool() {
  local tool="$1" status reason line
  local detail
  detail="$(state_probe_detail "${tool}")"
  status="${detail%%$'\t'*}"
  reason="${detail#*$'\t'}"

  # Persist the live result so the ledger tracks verification too.
  state_write "${tool}" "${status}" verify 0 "" "${reason}" ""

  case "${status}" in
    OK)
      if state_resolve_check "${tool}"; then
        printf '  \e[1;32m%-28s OK\e[0m\n' "${tool}"
        ((PASSED_CMDS++)) || true
      else
        printf '  \e[1;32m%-28s OK \e[2m(presence)\e[0m\n' "${tool}"
        ((PASSED_CMDS++)) || true
        ((PRESENCE_OK++)) || true
      fi
      return 0
      ;;
    ABSENT)
      printf '  \e[1;31m%-28s ABSENT\e[0m\n' "${tool}"
      MISSING_CMDS+=("${tool}")
      return 1
      ;;
    PARTIAL)
      printf '  \e[1;33m%-28s PARTIAL\e[0m\n' "${tool}"
      FAILED_CMDS+=("${tool} (PARTIAL: ${reason})")
      return 1
      ;;
    *)
      printf '  \e[1;31m%-28s BROKEN\e[0m\n' "${tool}"
      FAILED_CMDS+=("${tool} (BROKEN: ${reason})")
      return 1
      ;;
  esac
}

# verify_all <tool...>
verify_all() {
  PASSED_CMDS=0
  PRESENCE_OK=0
  MISSING_CMDS=()
  FAILED_CMDS=()
  local c
  for c in "$@"; do
    [ -n "$c" ] || continue
    verify_tool "${c}" || true
  done
}

verify_skip() {
  local tool="$1" why="${2:-excluded}"
  SKIPPED_CMDS+=("${tool} (${why})")
}

print_missing_report() {
  local total=$((PASSED_CMDS + ${#MISSING_CMDS[@]} + ${#FAILED_CMDS[@]}))
  local failed=$(( ${#MISSING_CMDS[@]} + ${#FAILED_CMDS[@]} ))
  section "Verification Summary: ${PASSED_CMDS}/${total} OK (${failed} not OK, ${#SKIPPED_CMDS[@]} skipped)"

  if [ "${PRESENCE_OK}" -gt 0 ]; then
    log "${PRESENCE_OK} tool(s) verified by presence only (no safe probe defined)."
  fi

  if [ "${#MISSING_CMDS[@]}" -gt 0 ]; then
    warn "${#MISSING_CMDS[@]} command(s) absent:"
    local m
    for m in "${MISSING_CMDS[@]}"; do warn "  - ${m}"; done
  fi

  if [ "${#FAILED_CMDS[@]}" -gt 0 ]; then
    warn "${#FAILED_CMDS[@]} command(s) present but not usable:"
    local f
    for f in "${FAILED_CMDS[@]}"; do warn "  - ${f}"; done
  fi

  if [ "${failed}" -eq 0 ]; then
    log "All verified commands are usable."
  fi
}

verify_failed() { [ $(( ${#MISSING_CMDS[@]} + ${#FAILED_CMDS[@]} )) -gt 0 ]; }
