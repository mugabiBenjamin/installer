#!/usr/bin/env bash
# modules/04-windows-ad.sh
# Phase 6 Module: Active Directory & Windows Exploitation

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
# shellcheck source=lib/git.sh
source "${SCRIPT_DIR}/lib/git.sh"
# shellcheck source=lib/trap.sh
source "${SCRIPT_DIR}/lib/trap.sh"
# shellcheck source=managers/uv.sh
source "${SCRIPT_DIR}/managers/uv.sh"
# shellcheck source=managers/ruby.sh
source "${SCRIPT_DIR}/managers/ruby.sh"
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 04: Windows & Active Directory Attacks"

IMPACKET_DIR="${TOOLS_DIR}/impacket"
NXC_DIR="${TOOLS_DIR}/netexec"
PWNCAT_DIR="${TOOLS_DIR}/pwncat-cs"
LIGOLO_DIR="${TOOLS_DIR}/ligolo"
CHISEL_DIR="${TOOLS_DIR}/chisel"

install_impacket() {
  _LAST_ARTIFACT_DIR="${IMPACKET_DIR}"
  clone_or_update "https://github.com/fortra/impacket.git" "${IMPACKET_DIR}" || return 1
  uv_venv_create "${IMPACKET_DIR}" && uv_pip_install_in "${IMPACKET_DIR}" -e . \
    || { warn "Impacket: uv pip install failed"; return 1; }

  # Upstream installs scripts as psexec.py, wmiexec.py, etc. Symlink them to
  # the impacket-* names the rest of the tooling expects.
  local script
  for script in "${IMPACKET_DIR}/.venv/bin/"*.py; do
    [ -x "$script" ] || continue
    sudo ln -sf "$script" "${OSINT_BIN}/impacket-$(basename "$script" .py)"
  done
  hash -r
  local cmd
  for cmd in impacket-secretsdump impacket-psexec impacket-wmiexec; do
    command -v "$cmd" >/dev/null 2>&1 || { warn "Impacket: $cmd still missing"; return 1; }
  done
  _LAST_INSTALL_METHOD="uv"
}

install_nxc() {
  _LAST_ARTIFACT_DIR="${NXC_DIR}"
  clone_or_update "https://github.com/Pennyw0rth/NetExec.git" "${NXC_DIR}" || return 1
  uv_venv_create "${NXC_DIR}" && uv_pip_install_in "${NXC_DIR}" -e . \
    || { warn "NetExec: uv pip install failed"; return 1; }
  sudo ln -sf "${NXC_DIR}/.venv/bin/nxc" "${OSINT_BIN}/nxc" || return 1
  sudo ln -sf "${NXC_DIR}/.venv/bin/netexec" "${OSINT_BIN}/netexec" 2>/dev/null || true
  _LAST_INSTALL_METHOD="uv"
}

install_bloodhound_cli() {
  local url dir tar
  url=$(fetch_latest_github_release "SpecterOps/bloodhound-cli" "bloodhound-cli-linux-amd64\\.tar\\.gz" "md5")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve BloodHound CLI release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  tar="$(mktemp "${TMP_DIR}/bloodhound-cli.XXXXXX.tar.gz")" || return 1
  dir="$(mktemp -d "${TMP_DIR}/bloodhound-cli.XXXXXX")" || { rm -f "${tar}"; return 1; }
  register_tmp "${tar}"
  register_tmp "${dir}"
  wget -q --show-progress -O "${tar}" "${url}" && tar -xzf "${tar}" -C "${dir}" \
    && sudo install -m 0755 "${dir}/bloodhound-cli" "${OSINT_BIN}/bloodhound-cli" \
    || { warn "BloodHound CLI: download/install failed"; return 1; }
}

install_kerbrute() {
  local url
  url=$(fetch_latest_github_release "ropnop/kerbrute" "linux_amd64")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve kerbrute release URL"
    return 1
  fi
  download_binary "${url}" "${OSINT_BIN}/kerbrute"
}

install_enum4linux_ng() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/enum4linux-ng"
  install_git_uv_tool "https://github.com/cddmp/enum4linux-ng.git" \
    "${TOOLS_DIR}/enum4linux-ng" "requirements.txt" "enum4linux-ng.py" "${OSINT_BIN}/enum4linux-ng"
}

install_ligolo() {
  local proxy_url agent_url win_url
  _LAST_ARTIFACT_DIR="${LIGOLO_DIR}"
  proxy_url=$(fetch_latest_github_release "nicocha30/ligolo-ng" "proxy.*linux.*amd64.*tar\\.gz" "agent\|arm\|386")
  agent_url=$(fetch_latest_github_release "nicocha30/ligolo-ng" "agent.*linux.*amd64.*tar\\.gz" "proxy\|arm\|386")
  win_url=$(fetch_latest_github_release "nicocha30/ligolo-ng" "agent.*windows.*amd64.*tar\\.gz" "proxy\|arm\|386")

  local ok=false
  if [ -n "${proxy_url:-}" ] \
    && download_and_extract_tar "${proxy_url}" "${LIGOLO_DIR}" "proxy" \
    && sudo mv "${LIGOLO_DIR}/proxy" "${OSINT_BIN}/ligolo-proxy"; then
    ok=true
  else
    warn "Could not install ligolo-ng proxy"
  fi

  if [ -n "${agent_url:-}" ] \
    && download_and_extract_tar "${agent_url}" "${LIGOLO_DIR}" "agent"; then
    sudo mv "${LIGOLO_DIR}/agent" "${TOOLS_DIR}/ligolo-agent-linux-amd64" || true
  fi
  if [ -n "${win_url:-}" ] \
    && download_and_extract_tar "${win_url}" "${LIGOLO_DIR}" "agent.exe"; then
    sudo mv "${LIGOLO_DIR}/agent.exe" "${TOOLS_DIR}/ligolo-agent-windows-amd64.exe" || true
  fi

  _LAST_INSTALL_METHOD="github"
  [ "$ok" = true ]
}

install_chisel() {
  local url win_url
  _LAST_ARTIFACT_DIR="${CHISEL_DIR}"
  url=$(fetch_latest_github_release "jpillora/chisel" "linux_amd64\\.gz" "arm\|386")
  win_url=$(fetch_latest_github_release "jpillora/chisel" "windows_amd64\\.gz" "arm\|386")

  local ok=true
  if [ -n "${url:-}" ]; then
    download_and_gunzip "${url}" "${OSINT_BIN}/chisel" || ok=false
  else
    ok=false
  fi
  if [ -n "${win_url:-}" ]; then
    download_and_gunzip "${win_url}" "${TOOLS_DIR}/chisel-windows-amd64.exe" || true
  fi
  _LAST_INSTALL_METHOD="github"
  [ "$ok" = true ]
}

install_pwncat() {
  _LAST_ARTIFACT_DIR="${PWNCAT_DIR}"
  uv_tool_install pwncat-cs pwncat-cs pwncat-cs pwncat-cs || true

  # pwncat-cs 0.5.4 still imports pkg_resources; that needs setuptools<81 and
  # an explicit import on Python 3.12.
  uv_pip_install_in "${PWNCAT_DIR}" 'setuptools<81' \
    || { warn "pwncat: failed to install setuptools compatibility dependency"; return 1; }

  cat > "${PWNCAT_DIR}/pwncat-import-shim.py" <<'PY' || return 1
import sys
import setuptools  # noqa: F401
from pwncat.__main__ import main

sys.argv[0] = "pwncat"
main()
PY
  sudo rm -f "${OSINT_BIN}/pwncat"
  sudo tee "${OSINT_BIN}/pwncat" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
exec "${PWNCAT_DIR}/.venv/bin/python" "${PWNCAT_DIR}/pwncat-import-shim.py" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/pwncat"
  _LAST_INSTALL_METHOD="uv"
}

section "Impacket"
# Guard on impacket-psexec: Debian's python3-impacket provides secretsdump and
# wmiexec wrappers but ships psexec only as an example script, so guarding on
# secretsdump would skip the upstream install and leave psexec absent.
ensure_artifact impacket-psexec "${IMPACKET_DIR}" install_impacket
ensure_cmd impacket-secretsdump install_impacket
ensure_cmd impacket-wmiexec install_impacket

section "Core AD Frameworks"
ensure_cmd evil-winrm gem_install evil-winrm
ensure_artifact nxc "${NXC_DIR}" install_nxc

section "BloodHound CE"

# BloodHound CE runs as a Docker stack; the CLI cannot do anything without it.
ensure_cmd docker apt_install docker.io
# This package installs the compose plugin as a file, not a PATH binary.
ensure_file /usr/libexec/docker/cli-plugins/docker-compose apt_install docker-compose-v2
ensure_cmd bloodhound-cli install_bloodhound_cli
ensure_cmd bloodhound-python uv_tool_install bloodhound-python bloodhound bloodhound-python

section "AD Enumeration Scripts"
ensure_cmd kerbrute install_kerbrute
ensure_artifact enum4linux-ng "${TOOLS_DIR}/enum4linux-ng" install_enum4linux_ng
ensure_cmd ldapdomaindump uv_tool_install ldapdomaindump ldapdomaindump ldapdomaindump
ensure_cmd pypykatz uv_tool_install pypykatz pypykatz pypykatz

section "Pivoting & Tunnelling"
ensure_artifact ligolo-proxy "${LIGOLO_DIR}" install_ligolo
ensure_artifact chisel "${CHISEL_DIR}" install_chisel

section "Advanced Shell Handlers"
ensure_artifact pwncat "${PWNCAT_DIR}" install_pwncat

section "Post-Install Instructions"

log "Module 04: Windows AD tools complete."
echo ""
echo "====================================================================="
echo " ── BloodHound CE (first-run setup) ──────────────────────────────"
echo "   1. Start the Docker stack: bloodhound-cli install"
echo "   2. Browse to:              http://localhost:8080/ui/login"
echo "   3. Read the initial admin password from: bloodhound-cli logs"
echo "   Collect data: bloodhound-python -u <user> -p <pass> -d <domain> -c All"
echo ""
echo " ── Ligolo-ng (interface setup, run once) ────────────────────────"
echo "   sudo ip tuntap add user \$USER mode tun ligolo"
echo "   sudo ip link set ligolo up"
echo "   Then run the proxy:  ligolo-proxy -selfcert -laddr 0.0.0.0:11601"
echo "   Drop ligolo-agent binaries from ${TOOLS_DIR} onto the target"
echo "====================================================================="

module_finish "Module 04"
