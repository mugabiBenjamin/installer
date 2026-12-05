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

install_rustscan() {
  local url zip dir tar member
  url=$(fetch_latest_github_release "bee-san/RustScan" "x86_64-linux-rustscan.*\\.zip" \
    "macos\\|windows\\|aarch64\\|x86-linux")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve rustscan release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  zip="$(mktemp "${TMP_DIR}/rustscan.XXXXXX.zip")" || return 1
  dir="$(mktemp -d "${TMP_DIR}/rustscan.XXXXXX")" || { rm -f "${zip}"; return 1; }
  register_tmp "${zip}"
  register_tmp "${dir}"
  # The x86_64 linux asset is a zip that contains a tar.gz, so unzip first and
  # then extract the archive inside it.
  if ! wget -q --show-progress -O "${zip}" "${url}" || ! unzip -qo "${zip}" -d "${dir}"; then
    warn "rustscan: download or unzip failed"
    return 1
  fi
  tar="$(find "${dir}" -maxdepth 2 -type f -name '*.tar.gz' -print -quit)"
  if [ -z "${tar}" ]; then
    warn "rustscan: no tarball inside ${url}"
    return 1
  fi
  tar -xzf "${tar}" -C "${dir}" || { warn "rustscan: extraction failed"; return 1; }
  member="$(find "${dir}" -maxdepth 2 -type f -name rustscan -print -quit)"
  if [ -z "${member}" ]; then
    warn "rustscan: binary missing after extraction"
    return 1
  fi
  sudo install -Dm755 "${member}" "${OSINT_BIN}/rustscan"
}

section "Advanced Discovery & Enumeration"

ensure_cmd rustscan install_rustscan
ensure_cmd amass go_install github.com/owasp-amass/amass/v4/cmd/amass
ensure_cmd naabu go_install github.com/projectdiscovery/naabu/v2/cmd/naabu

section "SMB Enumeration"

ensure_cmd smbclient apt_install smbclient
ensure_cmd smbmap apt_install smbmap

section "SNMP & Datastores"

ensure_cmd onesixtyone apt_install onesixtyone
ensure_cmd snmpwalk apt_install snmp
ensure_cmd redis-cli apt_install redis-tools

log "Module 01: Network scanning tools complete."

module_finish "Module 01"
