#!/usr/bin/env bash
# modules/07-network-attacks.sh
# Phase 8 Module: Active Network Protocol Attacks & Poisoning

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
# shellcheck source=lib/github.sh
source "${SCRIPT_DIR}/lib/github.sh"
# shellcheck source=managers/uv.sh
source "${SCRIPT_DIR}/managers/uv.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 07: Network Protocol Attacks"

install_responder() {
  local dir="${TOOLS_DIR}/Responder"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/lgandx/Responder.git" "${dir}" || return 1
  [ -f "${dir}/Responder.py" ] || { warn "Responder.py missing after clone"; return 1; }
  [ -f "${dir}/requirements.txt" ] \
    || { warn "Responder requirements.txt missing after clone"; return 1; }

  uv_venv_create "${dir}" || { warn "Responder: uv venv failed"; return 1; }
  uv_pip_install_in "${dir}" -r requirements.txt \
    || { warn "Responder: uv pip install failed"; return 1; }

  sudo rm -f "${OSINT_BIN}/responder"
  sudo tee "${OSINT_BIN}/responder" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
if [ \$# -eq 0 ]; then
  echo -e "\e[1;33m[!] Usage: sudo responder -I <interface>\e[0m"
  echo -e "    Example: sudo responder -I eth0"
  exit 1
fi
exec sudo "${dir}/.venv/bin/python" "${dir}/Responder.py" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/responder"
  _LAST_INSTALL_METHOD="uv"
}

install_mitm6() {
  uv_tool_install "mitm6" "mitm6" "mitm6" || return 1
  # Replace the default uv symlink with a wrapper that enforces sudo and hints
  # usage. Remove first: tee would otherwise follow the symlink and overwrite
  # the venv entry point.
  sudo rm -f "${OSINT_BIN}/mitm6"
  sudo tee "${OSINT_BIN}/mitm6" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
if [ \$# -eq 0 ]; then
  echo -e "\e[1;33m[!] Usage: sudo mitm6 -i <interface> -d <domain>\e[0m"
  echo -e "    Example: sudo mitm6 -i eth0 -d local.corp"
  exit 1
fi
exec sudo "${TOOLS_DIR}/mitm6/.venv/bin/mitm6" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/mitm6"
  _LAST_INSTALL_METHOD="uv"
}

install_bettercap() {
  local url
  url=$(fetch_latest_github_release "bettercap/bettercap" "linux_amd64.*\\.zip")
  if [ -n "${url:-}" ]; then
    _LAST_INSTALL_METHOD="github"
    download_and_unzip "${url}" "${OSINT_BIN}" "bettercap" && return 0
  else
    warn "Could not resolve bettercap GitHub release; falling back to brew..."
  fi
  brew_install bettercap
}

install_petitpotam() {
  local dir="${TOOLS_DIR}/PetitPotam"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/topotam/PetitPotam.git" "${dir}" || return 1
  [ -f "${dir}/PetitPotam.py" ] || { warn "PetitPotam.py missing after clone"; return 1; }

  # Upstream has no requirements.txt but imports impacket directly, so the
  # venv cannot be empty. impacket is installed through uv like every other
  # Python dependency; the host python3 is never used.
  uv_venv_create "${dir}" || { warn "PetitPotam: uv venv failed"; return 1; }
  uv_pip_install_in "${dir}" impacket \
    || { warn "PetitPotam: uv pip install impacket failed"; return 1; }

  sudo rm -f "${OSINT_BIN}/petitpotam"
  sudo tee "${OSINT_BIN}/petitpotam" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
exec "${dir}/.venv/bin/python" "${dir}/PetitPotam.py" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/petitpotam"
  _LAST_INSTALL_METHOD="uv"
}

section "Responder"
ensure_artifact responder "${TOOLS_DIR}/Responder" install_responder

section "IPv6/DNS Poisoning (mitm6)"
ensure_artifact mitm6 "${TOOLS_DIR}/mitm6" install_mitm6

section "Bettercap"
ensure_cmd bettercap install_bettercap

section "Coercion Tools"
ensure_cmd coercer uv_tool_install coercer coercer coercer
ensure_artifact petitpotam "${TOOLS_DIR}/PetitPotam" install_petitpotam

echo ""
echo "====================================================================="
echo " ── Network Attacks Notice ────────────────────────────────────────"
echo "   Responder and mitm6 require a live network interface and must"
echo "   be run with sudo (wrappers have been created to enforce this)."
echo "====================================================================="
log "Module 07: Network attack tools complete."

module_finish "Module 07"
