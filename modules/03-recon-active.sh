#!/usr/bin/env bash
# modules/03-recon-active.sh
# Phase 5 Module: Active DNS & Infrastructure Reconnaissance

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

banner "Module 03 (Active): Active Recon & Content Discovery"

install_linkfinder() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/LinkFinder"
  install_git_uv_tool "https://github.com/GerbenJavado/LinkFinder.git" \
    "${TOOLS_DIR}/LinkFinder" "requirements.txt" "linkfinder.py" "${OSINT_BIN}/linkfinder"
}

install_secretfinder() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/SecretFinder"
  install_git_uv_tool "https://github.com/m4ll0k/SecretFinder.git" \
    "${TOOLS_DIR}/SecretFinder" "requirements.txt" "SecretFinder.py" "${OSINT_BIN}/secretfinder"
}

section "Active Enumeration Utilities"

ensure_cmd dnsrecon uv_tool_install dnsrecon dnsrecon dnsrecon
ensure_cmd dnsenum apt_install dnsenum
ensure_cmd wafw00f uv_tool_install wafw00f wafw00f wafw00f
ensure_cmd arjun uv_tool_install arjun arjun arjun
ensure_cmd paramspider uv_tool_install paramspider "git+https://github.com/devanshbatham/ParamSpider.git" paramspider
ensure_cmd git-dumper uv_tool_install git-dumper git-dumper git-dumper

section "Python Discovery Scripts"

ensure_artifact linkfinder "${TOOLS_DIR}/LinkFinder" install_linkfinder
ensure_artifact secretfinder "${TOOLS_DIR}/SecretFinder" install_secretfinder

section "Go Discovery Scripts"

ensure_cmd dalfox go_install github.com/hahwul/dalfox/v2
ensure_cmd metabigor go_install github.com/j3ssie/metabigor
ensure_cmd gau go_install github.com/lc/gau/v2/cmd/gau

section "Resolution & Visual Recon"

install_massdns() {
  if apt_install massdns; then
    return 0
  fi
  # No massdns package in the target Ubuntu release; build it instead.
  local dir="${TOOLS_DIR}/massdns"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/blechschmidt/massdns.git" "${dir}" || return 1
  build_in_dir "${dir}" || return 1
  [ -x "${dir}/bin/massdns" ] || { warn "massdns build produced no bin/massdns"; return 1; }
  sudo ln -sf "${dir}/bin/massdns" "${OSINT_BIN}/massdns"
  _LAST_INSTALL_METHOD="build"
}

ensure_artifact massdns "${TOOLS_DIR}/massdns" install_massdns
ensure_cmd puredns go_install github.com/d3mondev/puredns/v2
ensure_cmd gowitness go_install github.com/sensepost/gowitness
ensure_cmd alterx go_install github.com/projectdiscovery/alterx/cmd/alterx
ensure_cmd asnmap go_install github.com/projectdiscovery/asnmap/cmd/asnmap
ensure_cmd cdncheck go_install github.com/projectdiscovery/cdncheck/cmd/cdncheck

section "Recon Utilities"

# anew diffs new results against a saved baseline, the primitive behind
# continuous-recon workflows.
ensure_cmd anew go_install github.com/tomnomnom/anew

log "Module 03 (Active): Recon tools complete."

module_finish "Module 03"
