#!/usr/bin/env bash
# modules/06-web-attacks.sh
# Phase 8 Module: Focused Web Application Attack Frameworks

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
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 06: Web Application Attacks"

install_xsstrike() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/XSStrike"
  install_git_uv_tool "https://github.com/s0md3v/XSStrike.git" \
    "${TOOLS_DIR}/XSStrike" "requirements.txt" "xsstrike.py" "${OSINT_BIN}/xsstrike"
}

install_jwt_tool() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/jwt_tool"
  install_git_uv_tool "https://github.com/ticarpi/jwt_tool.git" \
    "${TOOLS_DIR}/jwt_tool" "requirements.txt" "jwt_tool.py" "${OSINT_BIN}/jwt_tool"
}

install_commix() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/commix"
  # Commix is stdlib-only, so skip the requirements step.
  install_git_uv_tool "https://github.com/commixproject/commix.git" \
    "${TOOLS_DIR}/commix" "" "commix.py" "${OSINT_BIN}/commix"
}

install_ghauri() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/ghauri"
  install_git_uv_tool "https://github.com/r0oth3x49/ghauri.git" \
    "${TOOLS_DIR}/ghauri" "requirements.txt" "ghauri.py" "${OSINT_BIN}/ghauri"
}

section "Go Web Attack Tools"

# dalfox is also installed by 03-recon-active; the guard makes the overlap safe.
ensure_cmd dalfox go_install github.com/hahwul/dalfox/v2
ensure_cmd byp4xx go_install github.com/lobuhi/byp4xx
ensure_cmd interactsh-client go_install github.com/projectdiscovery/interactsh/cmd/interactsh-client

section "Python Web Attack Frameworks"

ensure_cmd corscanner uv_tool_install corscanner corscanner corscanner
ensure_artifact xsstrike "${TOOLS_DIR}/XSStrike" install_xsstrike
ensure_artifact jwt_tool "${TOOLS_DIR}/jwt_tool" install_jwt_tool
ensure_artifact commix "${TOOLS_DIR}/commix" install_commix
ensure_artifact ghauri "${TOOLS_DIR}/ghauri" install_ghauri

log "Module 06: Web application attack tools complete."

module_finish "Module 06"
