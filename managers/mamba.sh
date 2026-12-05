#!/usr/bin/env bash
# managers/mamba.sh
# Miniforge / Mamba package manager initialization.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/env.sh
source "${SCRIPT_DIR}/lib/env.sh"
# shellcheck source=lib/trap.sh
source "${SCRIPT_DIR}/lib/trap.sh"
# shellcheck source=lib/github.sh
source "${SCRIPT_DIR}/lib/github.sh"

install_mamba() {
  log "Setting up Mamba (Miniforge)..."

  if [ -x "${MINIFORGE_DIR}/bin/mamba" ]; then
    log "Mamba already installed — updating..."
    "${MINIFORGE_DIR}/bin/mamba" update -n base -c conda-forge mamba -y \
      || warn "Mamba update failed"
  else
    local installer_url tmp_mamba
    installer_url=$(fetch_latest_github_release "conda-forge/miniforge" "Linux-x86_64\\.sh")

    if [ -n "${installer_url:-}" ]; then
      tmp_mamba="$(mktemp "${TMP_DIR}/miniforge.XXXXXX.sh")" || return 1
      register_tmp "${tmp_mamba}"
      # MINIFORGE_DIR is a system prefix (/opt/miniforge3 by default). The
      # installer runs unprivileged and cannot create it, so create the parent
      # with sudo and hand it to the operator before running the installer.
      sudo mkdir -p "${MINIFORGE_DIR}" \
        && sudo chown "$USER":"$USER" "${MINIFORGE_DIR}" \
        || { warn "Could not prepare ${MINIFORGE_DIR}"; return 1; }
      if wget -q --show-progress -O "${tmp_mamba}" "${installer_url}" \
        && bash "${tmp_mamba}" -b -u -p "${MINIFORGE_DIR}"; then
        log "Mamba installed at ${MINIFORGE_DIR}"
      else
        warn "Failed to install Mamba"
        return 1
      fi
    else
      warn "Could not resolve Miniforge installer URL — skipping."
      return 1
    fi
  fi

  # Append, not prepend: Miniforge ships a `httpx` entry point that shadows
  # ProjectDiscovery's scanner, and Mamba is the least specific toolchain here.
  export_path "${MINIFORGE_DIR}/bin" append
  return 0
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  install_mamba
fi
