#!/usr/bin/env bash
# modules/08-passwords.sh
# Phase 4 Module: Password Cracking & Wordlist Generators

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
# shellcheck source=managers/uv.sh
source "${SCRIPT_DIR}/managers/uv.sh"

banner "Module 08: Password Cracking & Analysis"

install_cupp() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/cupp"
  # cupp has no requirements file.
  install_git_uv_tool "https://github.com/Mebus/cupp.git" \
    "${TOOLS_DIR}/cupp" "" "cupp.py" "${OSINT_BIN}/cupp"
}

install_username_anarchy() {
  local dir="${TOOLS_DIR}/username-anarchy"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/urbanadventurer/username-anarchy.git" "${dir}" || return 1
  [ -x "${dir}/username-anarchy" ] || { warn "username-anarchy script missing"; return 1; }
  sudo ln -sf "${dir}/username-anarchy" "${OSINT_BIN}/username-anarchy"
  _LAST_INSTALL_METHOD="git"
}

section "Core Crackers"

ensure_cmd hashcat apt_install hashcat
ensure_cmd john apt_install john
ensure_cmd hydra apt_install hydra
ensure_cmd fcrackzip apt_install fcrackzip
ensure_cmd pdfcrack apt_install pdfcrack

section "Hash Identification"

# haiti is distributed as the haiti-hash Ruby gem, not a PyPI package.
ensure_cmd haiti gem_install haiti-hash
ensure_cmd nth uv_tool_install name-that-hash name-that-hash nth

section "Custom Wordlist Generation"

ensure_cmd cewl apt_or_gem_install cewl cewl
ensure_artifact cupp "${TOOLS_DIR}/cupp" install_cupp
ensure_artifact username-anarchy "${TOOLS_DIR}/username-anarchy" install_username_anarchy

log "Module 08: Password tools complete."

module_finish "Module 08"
