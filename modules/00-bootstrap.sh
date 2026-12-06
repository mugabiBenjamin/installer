#!/usr/bin/env bash
# modules/00-bootstrap.sh
# Phase 3 Module: Base system package setup & directory initialization
#
# NOT registered in CATEGORY_MAP: install.sh never runs this. Execute it once
# on a fresh host, before `bash install.sh`.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/pkg.sh
source "${SCRIPT_DIR}/lib/pkg.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 00: Bootstrap Base Environment"

# 1. Directory Initialization
section "Directory Initialization"
log "Creating base directory structure..."

sudo mkdir -p "${OSINT_BIN}"
sudo mkdir -p \
  "${TOOLS_DIR}" \
  "${POSTEXPLOIT_DIR}/linux" \
  "${POSTEXPLOIT_DIR}/windows" \
  "${WORDLISTS_DIR}" \
  "${SECLISTS_DIR}" \
  "${PAYLOADS_DIR}" \
  "${STATE_DIR}"

sudo chown -R "$USER":"$USER" \
  "${TOOLS_DIR}" \
  "${WORDLISTS_DIR}" \
  "${SECLISTS_DIR}" \
  "${PAYLOADS_DIR}" \
  "${STATE_DIR}" \
  || warn "Failed to set user ownership on some directories"

log "Directories initialized."

# 2. System Updates
section "System Updates"
log "Updating APT package lists..."
apt_update || warn "apt update encountered errors"

log "Upgrading installed packages..."
apt_upgrade || warn "apt upgrade encountered errors"

# 3. Base Package Installation
section "Core APT Dependencies"
log "Installing build tools, headers, and bootstrap utilities..."

BOOTSTRAP_PKGS=(
  build-essential curl wget git vim binutils htop gnupg tree make
  # python3-dev stays for native build headers (C extensions compiled by
  # uv-installed packages and by pwndbg). No venv is created from the apt
  # interpreter; managers/uv.sh provisions Python through uv.
  python3-venv python3-dev
  libxml2-dev libxslt1-dev libffi-dev libssl-dev
  libgmp-dev libmpfr-dev libmpc-dev
  ruby ruby-dev
  rlwrap socat proxychains4
  snmp snmp-mibs-downloader onesixtyone redis-tools
  bubblewrap
)

for pkg in "${BOOTSTRAP_PKGS[@]}"; do
  # dpkg -l succeeds for known-but-uninstalled packages (status "un"), so check
  # the actual installation status instead.
  if [ "$(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null)" = "install ok installed" ]; then
    log "apt: $pkg already installed"
  else
    apt_install "$pkg"
  fi
done

# locate is installed through ensure_cmd so the ledger records it and a rerun is
# a no-op. plocate's postinst creates /usr/bin/locate via update-alternatives
# and builds the initial index, so the package name and the binary name differ.
section "Search Index"
ensure_cmd locate apt_install plocate

# 4. SNMP Configuration
section "SNMP Configuration"
log "Enabling SNMP MIBs for enumeration tools..."

if [ -f "${SNMP_CONF}" ]; then
  sudo sed -i 's/^mibs :/#mibs :/' "${SNMP_CONF}" 2>/dev/null \
    && log "Commented out 'mibs :' in ${SNMP_CONF}" \
    || warn "Failed to modify ${SNMP_CONF}"
fi

if command -v download-mibs >/dev/null 2>&1; then
  sudo download-mibs 2>/dev/null \
    && log "SNMP MIBs downloaded and configured successfully" \
    || warn "download-mibs encountered an issue"
else
  warn "download-mibs command not found — SNMP setup incomplete"
fi

log "Module 00: Bootstrap complete."

module_finish "Module 00"
