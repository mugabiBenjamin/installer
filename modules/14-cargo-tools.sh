#!/usr/bin/env bash
# /opt/tools/installer/modules/14-cargo-tools.sh
# Phase 10 Module: Rust-based CLI Utilities via Cargo

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config/defaults.sh"
source "${SCRIPT_DIR}/lib/log.sh"
source "${SCRIPT_DIR}/lib/pkg.sh"
source "${SCRIPT_DIR}/managers/rust.sh"

banner "Module 14: Cargo Package Utilities"

section "Rust CLI Tools"

# Some crates link openssl-sys, which needs headers and pkg-config at build time.
if [ ! -f /usr/include/openssl/ssl.h ] || ! command -v pkg-config >/dev/null 2>&1; then
  log "Installing OpenSSL headers and pkg-config for crates that link OpenSSL..."
  apt_install libssl-dev || warn "cargo: libssl-dev install failed; crates linking OpenSSL may not build"
  apt_install pkg-config || warn "cargo: pkg-config install failed"
fi

# ripgrep installs as 'rg'
ensure_cmd rg cargo_install ripgrep

# fd-find installs as 'fd'
ensure_cmd fd cargo_install fd-find

ensure_cmd bat cargo_install bat
ensure_cmd hexyl cargo_install hexyl
ensure_cmd tokei cargo_install tokei
# x8 is not installed: its last release (4.3.2, 2023) pins a `time` crate that
# no longer compiles on current Rust ("type annotations needed for Box<_>").
# arjun and paramspider already cover parameter discovery.

log "Module 14: Cargo tools complete."
module_finish "Module 14"
