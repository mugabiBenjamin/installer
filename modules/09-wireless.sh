#!/usr/bin/env bash
# modules/09-wireless.sh
# Phase 8 Module: Wireless Audit & Frame Analysis Suite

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

export DEBIAN_FRONTEND=noninteractive

banner "Module 09: Wireless Security Tools"

install_hcxdumptool() {
  local url
  if apt_install hcxdumptool; then
    return 0
  fi
  warn "hcxdumptool not in apt — attempting GitHub release fallback..."
  url=$(fetch_latest_github_release "ZerBea/hcxdumptool" "x86_64.*linux")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve hcxdumptool release URL; manual compile may be required."
    return 1
  fi
  download_binary "${url}" "${OSINT_BIN}/hcxdumptool"
}

section "Aircrack-ng Suite"

ensure_cmd aircrack-ng apt_install aircrack-ng

section "HCX Tools"

# The hcxtools package provides hcxpcapngtool, hcxhashtool, etc., but no
# binary named "hcxtools".
ensure_cmd hcxpcapngtool apt_install hcxtools
ensure_cmd hcxdumptool install_hcxdumptool

echo ""
echo "====================================================================="
echo " ── Wireless Setup Notice ─────────────────────────────────────────"
echo "   Wireless attacks require a WiFi adapter that supports monitor"
echo "   mode and packet injection. The script cannot configure hardware."
echo "====================================================================="
log "Module 09: Wireless tools complete."

module_finish "Module 09"
