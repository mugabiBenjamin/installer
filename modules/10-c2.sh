#!/usr/bin/env bash
# modules/10-c2.sh
# Phase 9 Module: Command and Control (C2) Frameworks
# Note: Excluded from the default run; must be invoked with --only c2

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/pkg.sh
source "${SCRIPT_DIR}/lib/pkg.sh"
# shellcheck source=lib/github.sh
source "${SCRIPT_DIR}/lib/github.sh"
# shellcheck source=lib/git.sh
source "${SCRIPT_DIR}/lib/git.sh"
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 10: C2 Frameworks"

HAVOC_DIR="${TOOLS_DIR}/Havoc"

install_sliver() {
  # Upstream removed scripts/install.sh, so install the published release
  # binaries directly.
  local url tmp
  url=$(fetch_latest_github_release "BishopFox/sliver" "sliver-server_linux-amd64" "\.minisig")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve sliver-server release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  tmp="$(mktemp "${TMP_DIR}/sliver-server.XXXXXX")" || return 1
  register_tmp "${tmp}"
  wget -q --show-progress -O "${tmp}" "${url}" \
    && sudo install -Dm755 "${tmp}" "${OSINT_BIN}/sliver-server" \
    || { warn "Sliver server download/install failed"; return 1; }

  # The client is a separate asset; install it when available.
  local curl_url
  curl_url=$(fetch_latest_github_release "BishopFox/sliver" "sliver-client_linux-amd64" "\.minisig")
  if [ -n "${curl_url:-}" ]; then
    tmp="$(mktemp "${TMP_DIR}/sliver-client.XXXXXX")" || return 0
    register_tmp "${tmp}"
    wget -q -O "${tmp}" "${curl_url}" \
      && sudo install -Dm755 "${tmp}" "${OSINT_BIN}/sliver" \
      || warn "Sliver client download failed (server installed)"
  fi
}

install_havoc() {
  _LAST_ARTIFACT_DIR="${HAVOC_DIR}"
  HAVOC_DEPS=(
    cmake libssl-dev libboost-all-dev g++ mingw-w64 python3-dev
    qtbase5-dev libqt5websockets5-dev python3-websockets nasm
  )
  local pkg ok=true
  for pkg in "${HAVOC_DEPS[@]}"; do
    apt_install "$pkg" || ok=false
  done
  [ "$ok" = true ] || { warn "Havoc: dependency install incomplete"; return 1; }

  clone_or_update "https://github.com/HavocFramework/Havoc.git" "${HAVOC_DIR}" || return 1
  log "Building Havoc Teamserver and Client (this may take a while)..."
  build_in_dir "${HAVOC_DIR}" ts-build || warn "Havoc teamserver build encountered errors"
  build_in_dir "${HAVOC_DIR}" client-build || warn "Havoc client build encountered errors"

  [ -x "${HAVOC_DIR}/havoc" ] || { warn "Havoc binary not found; compilation may have failed."; return 1; }
  _LAST_INSTALL_METHOD="build"
}

section "Sliver C2"
ensure_cmd sliver-server install_sliver

section "Havoc C2"
ensure_file "${HAVOC_DIR}/havoc" install_havoc

echo ""
echo "====================================================================="
echo " ── C2 Frameworks Post-Install Setup ──────────────────────────────"
echo ""
echo " Sliver:"
echo "   Start Teamserver: sudo systemctl start sliver (if systemd supported)"
echo "                     or simply run 'sudo sliver-server'"
echo "   Start Client:     sliver"
echo ""
echo " Havoc:"
echo "   Havoc is intentionally not symlinked to PATH due to local assets."
echo "   Start Teamserver: cd ${HAVOC_DIR} && ./havoc server --profile profiles/havoc.yaotl -v --debug"
echo "   Start Client:     cd ${HAVOC_DIR} && ./havoc client"
echo "====================================================================="
log "Module 10: C2 tools complete."

module_finish "Module 10"
