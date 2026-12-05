#!/usr/bin/env bash
# managers/rust.sh
# Rustup toolchain installer and Cargo environment setup.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/env.sh
source "${SCRIPT_DIR}/lib/env.sh"

install_rust() {
  log "Setting up Rust (rustup)..."
  if ! command -v cargo >/dev/null 2>&1; then
    curl --proto '=https' --tlsv1.2 -sSf "${RUSTUP_INSTALL_URL}" \
      | sh -s -- -y --no-modify-path \
      || { warn "Rust installation failed"; return 1; }
  else
    log "Rust already present — updating..."
    rustup update stable || warn "Rust update failed"
  fi

  if [ -f "${CARGO_HOME}/env" ]; then
    # shellcheck disable=SC1090
    source "${CARGO_HOME}/env"
    persist_line 'cargo/env' ". \"${CARGO_HOME}/env\""
  fi

  export_path "${CARGO_HOME}/bin"

  if ! command -v cargo >/dev/null 2>&1; then
    warn "cargo is not on PATH after install"
    return 1
  fi
  return 0
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  install_rust
fi
