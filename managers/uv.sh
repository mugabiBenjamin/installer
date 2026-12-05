#!/usr/bin/env bash
# managers/uv.sh
# uv Python package manager, plus the pinned interpreter provisioned through uv.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/env.sh
source "${SCRIPT_DIR}/lib/env.sh"

install_uv() {
  log "Setting up uv..."
  if ! command -v uv >/dev/null 2>&1; then
    curl -LsSf "${UV_INSTALL_URL}" | sh \
      && log "uv installed successfully" \
      || { warn "Failed to install uv"; return 1; }
  else
    log "uv already installed."
  fi

  export_path "${UV_BIN_DIR}"

  if ! command -v uv >/dev/null 2>&1; then
    warn "uv is still not on PATH after install"
    return 1
  fi

  # Provision the interpreter through uv so no venv depends on the host's
  # python3 from apt.
  log "Installing Python ${PYTHON_PIN} via uv..."
  if uv python install "${PYTHON_PIN}"; then
    log "Python ${PYTHON_PIN} available to uv."
  else
    warn "uv could not install Python ${PYTHON_PIN}; venvs will fail to resolve it"
    return 1
  fi
  return 0
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  install_uv
fi
