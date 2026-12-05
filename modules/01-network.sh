#!/usr/bin/env bash
# modules/01-network.sh
# Phase 4 Module: Network Scanning & Enumeration Tools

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
# shellcheck source=managers/homebrew.sh
source "${SCRIPT_DIR}/managers/homebrew.sh"
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 01: Network Scanning & Enumeration"

install_wireshark() {
  echo "wireshark-common wireshark-common/install-setuid boolean true" | sudo debconf-set-selections
  apt_install wireshark && apt_install tshark || return 1
  sudo dpkg-reconfigure -f noninteractive wireshark-common 2>/dev/null || true
  sudo usermod -aG wireshark "$USER" || warn "Failed to add $USER to wireshark group"
  _LAST_INSTALL_METHOD="apt"
}

section "Core Network Scanners"

ensure_cmd nmap apt_install nmap
ensure_cmd tcpdump apt_install tcpdump
ensure_cmd masscan apt_install masscan

ensure_cmd wireshark install_wireshark
ensure_cmd tshark apt_install tshark

section "Advanced Discovery & Enumeration"

ensure_cmd rustscan brew_install rustscan
ensure_cmd amass brew_install amass
ensure_cmd naabu go_install github.com/projectdiscovery/naabu/v2/cmd/naabu

section "SMB Enumeration"

ensure_cmd smbclient apt_install smbclient
ensure_cmd smbmap apt_install smbmap

log "Module 01: Network scanning tools complete."

module_finish "Module 01"
