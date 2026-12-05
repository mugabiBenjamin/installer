#!/usr/bin/env bash
# install.sh
# Main orchestrator: parse flags -> bootstrap toolchains -> run modules -> verify.

set -uo pipefail

INSTALLER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export INSTALLER_DIR

# shellcheck source=config/defaults.sh
source "${INSTALLER_DIR}/config/defaults.sh"
# shellcheck source=config/categories.sh
source "${INSTALLER_DIR}/config/categories.sh"
# shellcheck source=lib/log.sh
source "${INSTALLER_DIR}/lib/log.sh"
# shellcheck source=lib/trap.sh
source "${INSTALLER_DIR}/lib/trap.sh"
# shellcheck source=lib/state.sh
source "${INSTALLER_DIR}/lib/state.sh"

SKIP_LIST=()
ONLY_LIST=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-ghidra) INSTALL_GHIDRA=false; shift ;;
    --no-pwndbg) INSTALL_PWNDBG=false; shift ;;
    --minimal)   MINIMAL=true; shift ;;
    --skip)
      IFS=',' read -r -a SKIP_LIST <<< "${2:-}"
      shift 2
      ;;
    --only)
      IFS=',' read -r -a ONLY_LIST <<< "${2:-}"
      shift 2
      ;;
    *)
      warn "Unknown flag: $1"
      shift
      ;;
  esac
done

# --minimal also disables the heavy optional components.
if [ "${MINIMAL}" = "true" ]; then
  INSTALL_GHIDRA=false
  INSTALL_PWNDBG=false
fi

# Flags must reach child module processes, which re-source config/defaults.sh.
export INSTALL_GHIDRA INSTALL_PWNDBG MINIMAL PYTHON_PIN STATE_DIR

_list_has() {
  local needle="$1"; shift
  local item
  for item in "$@"; do
    [ "$item" = "$needle" ] && return 0
  done
  return 1
}

# Resolve active categories.
SELECTED_CATEGORIES=()
if [ "${#ONLY_LIST[@]}" -gt 0 ]; then
  for cat in "${ONLY_LIST[@]}"; do
    if [[ -z "${CATEGORY_MAP[$cat]:-}" ]]; then
      warn "Category '$cat' not recognized — skipping"
      continue
    fi
    if [ "${MINIMAL}" = "true" ] && _list_has "$cat" "${MINIMAL_EXCLUDED[@]}"; then
      warn "Category '$cat' is excluded by --minimal — skipping"
      continue
    fi
    SELECTED_CATEGORIES+=("$cat")
  done
else
  for cat in "${ALL_CATEGORIES[@]}"; do
    _list_has "$cat" "${SKIP_LIST[@]}" && continue
    if [ "${MINIMAL}" = "true" ] && _list_has "$cat" "${MINIMAL_EXCLUDED[@]}"; then
      continue
    fi
    SELECTED_CATEGORIES+=("$cat")
  done
fi

if [ "${#SELECTED_CATEGORIES[@]}" -eq 0 ]; then
  err "No categories selected — nothing to install."
fi

banner "CTF Tools Modular Installer Framework"

# ---------------------------------------------------------------- toolchains
# Language runtimes are installed before any module so modules never have to
# bootstrap a runtime themselves.

NEEDED_TOOLCHAINS=()
for cat in "${SELECTED_CATEGORIES[@]}"; do
  for tc in ${CATEGORY_TOOLCHAINS[$cat]:-}; do
    _list_has "$tc" "${NEEDED_TOOLCHAINS[@]}" || NEEDED_TOOLCHAINS+=("$tc")
  done
done

command -v git >/dev/null 2>&1 || err "git is required but missing. Install it (apt-get install git) and re-run."

if [ "${#NEEDED_TOOLCHAINS[@]}" -gt 0 ]; then
  section "Toolchains: ${NEEDED_TOOLCHAINS[*]}"
  # Fixed order: Go and uv first; Mamba last so it never shadows Go binaries.
  for tc in golang uv rust ruby homebrew mamba; do
    _list_has "$tc" "${NEEDED_TOOLCHAINS[@]}" || continue
    manager="${MANAGERS_DIR}/${tc}.sh"
    if [ ! -f "${manager}" ]; then
      warn "Manager missing: ${manager}"
      continue
    fi
    log "Running manager: ${tc}"
    bash "${manager}" || warn "Manager ${tc} reported errors"
  done
fi

# Make manager-installed toolchains visible to child modules. Each module runs
# in its own bash process, so PATH must be exported here, not in a manager.
export PATH="${GOPATH}/bin:${GO_ROOT}/bin:${UV_BIN_DIR}:${CARGO_HOME}/bin:${MINIFORGE_DIR}/bin:${PATH}"
if [ -x "${BREW_PREFIX}/bin/brew" ]; then
  eval "$("${BREW_PREFIX}/bin/brew" shellenv)" 2>/dev/null || true
fi

# Critical toolchains hard-stop; optional ones degrade to warnings.
if _list_has uv "${NEEDED_TOOLCHAINS[@]}"; then
  command -v uv >/dev/null 2>&1 || err "uv is required for the selected categories but was not installed. Run: bash managers/uv.sh"
fi
if _list_has golang "${NEEDED_TOOLCHAINS[@]}"; then
  command -v go >/dev/null 2>&1 || err "go is required for the selected categories but was not installed. Run: bash managers/golang.sh"
fi

# ---------------------------------------------------------------- modules

MODULES_TO_RUN=()
for cat in "${SELECTED_CATEGORIES[@]}"; do
  if [[ -n "${CATEGORY_MAP[$cat]:-}" ]]; then
    for mod_file in ${CATEGORY_MAP[$cat]}; do
      MODULES_TO_RUN+=("$mod_file")
    done
  else
    warn "Category '$cat' not recognized — skipping"
  fi
done

FAILED_MODULES=()

for mod in "${MODULES_TO_RUN[@]}"; do
  mod_path="${MODULES_DIR}/${mod}"
  if [ -f "${mod_path}" ]; then
    log "Executing module: ${mod}"
    if bash "${mod_path}"; then
      log "Module passed: ${mod}"
    else
      warn "Module reported non-zero status: ${mod}"
      FAILED_MODULES+=("${mod}")
    fi
  else
    warn "Module file missing: ${mod_path}"
    FAILED_MODULES+=("${mod}")
  fi
done

# ---------------------------------------------------------------- verification

if [ -f "${INSTALLER_DIR}/verify/verify.sh" ]; then
  category_csv="$(IFS=','; printf '%s' "${SELECTED_CATEGORIES[*]}")"
  log "Verifying categories: ${category_csv}"
  bash "${INSTALLER_DIR}/verify/verify.sh" --only "${category_csv}" \
    || warn "Verification reported unusable or missing binaries"
fi

if [ "${#FAILED_MODULES[@]}" -gt 0 ]; then
  err "Installation finished with failed modules: ${FAILED_MODULES[*]}"
fi

log "Run completed."
