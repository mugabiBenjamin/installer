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

install_tplmap() {
  local dir="${TOOLS_DIR}/tplmap"
  _LAST_ARTIFACT_DIR="${dir}"
  # Upstream pins Python-2-era requirements including wsgiref==0.1.2, which has
  # no Python 3 build. The core only needs an HTTP client and a YAML parser, so
  # install modern versions instead of the frozen file.
  install_git_uv_tool "https://github.com/epinna/tplmap.git" \
    "${dir}" "" "tplmap.py" "${OSINT_BIN}/tplmap" "requests pyyaml urllib3 six"
}

install_searchsploit() {
  local dir="${TOOLS_DIR}/exploitdb"
  _LAST_ARTIFACT_DIR="${dir}"
  if apt_install exploitdb; then
    return 0
  fi
  # exploitdb is absent from the target Ubuntu release; clone the mirror.
  clone_or_update "https://gitlab.com/exploit-database/exploitdb.git" "${dir}" || return 1
  [ -f "${dir}/searchsploit" ] || { warn "searchsploit missing after clone"; return 1; }
  sudo ln -sf "${dir}/searchsploit" "${OSINT_BIN}/searchsploit"
  _LAST_INSTALL_METHOD="git"
}

section "Go Web Attack Tools"

# dalfox is also installed by 03-recon-active; the guard makes the overlap safe.
ensure_cmd dalfox go_install github.com/hahwul/dalfox/v2
# byp4xx stopped compiling in Nov 2026 (unused import, redeclared vars) and
# publishes no tags to pin. nomore403 covers the same 403-bypass workflow.
ensure_cmd nomore403 go_install github.com/devploit/nomore403
ensure_cmd interactsh-client go_install github.com/projectdiscovery/interactsh/cmd/interactsh-client

section "Python Web Attack Frameworks"

ensure_cmd corscanner uv_tool_install corscanner corscanner corscanner
ensure_artifact jwt_tool "${TOOLS_DIR}/jwt_tool" install_jwt_tool
ensure_artifact commix "${TOOLS_DIR}/commix" install_commix
ensure_artifact ghauri "${TOOLS_DIR}/ghauri" install_ghauri

section "Injection & Reference Lookup"

# CRLF injection has no coverage elsewhere.
ensure_cmd crlfuzz go_install github.com/dwisiswant0/crlfuzz/cmd/crlfuzz
# SSTI detection; upstream is lightly maintained.
ensure_artifact tplmap "${TOOLS_DIR}/tplmap" install_tplmap
# Offline Exploit-DB lookup to pair with version fingerprinting.
ensure_artifact searchsploit "${TOOLS_DIR}/exploitdb" install_searchsploit

section "CMS-Specific Attacks"

# WordPress is the highest-yield CMS target; no other module covers it.
ensure_cmd wpscan gem_install wpscan

log "Module 06: Web application attack tools complete."

module_finish "Module 06"
