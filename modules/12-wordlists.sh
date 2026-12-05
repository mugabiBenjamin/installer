#!/usr/bin/env bash
# modules/12-wordlists.sh
# Phase 4 Module: Standard Wordlist Repositories (SecLists, PayloadAllTheThings)

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/pkg.sh
source "${SCRIPT_DIR}/lib/pkg.sh"
# shellcheck source=lib/git.sh
source "${SCRIPT_DIR}/lib/git.sh"

banner "Module 12: Wordlists & Payloads"

install_seclists() {
  clone_shallow "https://github.com/danielmiessler/SecLists.git" "${SECLISTS_DIR}"
}

install_payloads() {
  clone_shallow "https://github.com/swisskyrepo/PayloadsAllTheThings.git" "${PAYLOADS_DIR}"
}

install_rockyou() {
  if [ -f "${WORDLISTS_DIR}/rockyou.txt.gz" ]; then
    sudo gzip -d "${WORDLISTS_DIR}/rockyou.txt.gz" || { warn "Failed to extract rockyou.txt.gz"; return 1; }
    return 0
  fi
  download_binary "${ROCKYOU_TXT_URL}" "${WORDLISTS_DIR}/rockyou.txt"
}

install_wordlist_symlink() {
  ln -s "${WORDLISTS_DIR}" "${HOME}/wordlists" || { warn "Failed to create ~/wordlists symlink"; return 1; }
}

section "SecLists"
ensure_dir "${SECLISTS_DIR}" install_seclists

section "RockYou"
ensure_file "${WORDLISTS_DIR}/rockyou.txt" install_rockyou

section "PayloadsAllTheThings"
ensure_dir "${PAYLOADS_DIR}" install_payloads

section "User Directory Symlink"
if [ ! -L "${HOME}/wordlists" ] && [ ! -d "${HOME}/wordlists" ]; then
  log "Creating ~/wordlists symlink..."
  install_wordlist_symlink
else
  log "~/wordlists symlink already exists — skipping"
fi

log "Module 12: Wordlists environment complete."

module_finish "Module 12"
