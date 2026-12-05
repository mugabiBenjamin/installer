#!/usr/bin/env bash
# modules/11-re-forensics.sh
# Phase 4 Module: Reverse Engineering, Binary Analysis & Forensics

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
# shellcheck source=managers/uv.sh
source "${SCRIPT_DIR}/managers/uv.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 11: RE, Forensics & Steganography"

GHIDRA_DIR="${TOOLS_DIR}/ghidra"
RIZIN_DIR="${TOOLS_DIR}/rizin"
PWNDBG_DIR="${TOOLS_DIR}/pwndbg"

install_rizin() {
  if apt_install rizin; then
    return 0
  fi
  command -v xz >/dev/null 2>&1 || apt_install xz-utils || true
  local url
  url=$(fetch_latest_github_release "rizinorg/rizin" "static-x86_64\\.tar\\.xz")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve rizin release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_extract_tarxz_to "${url}" "${RIZIN_DIR}" || return 1
  sudo ln -sf "${RIZIN_DIR}/bin/rizin" "${OSINT_BIN}/rizin"
}

install_cutter() {
  if apt_install cutter; then
    return 0
  fi
  local url
  url=$(fetch_latest_github_release "rizinorg/cutter" "AppImage" "\\.zsync")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve Cutter AppImage URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_binary "${url}" "${TOOLS_DIR}/cutter.AppImage" || return 1
  sudo ln -sf "${TOOLS_DIR}/cutter.AppImage" "${OSINT_BIN}/cutter"
}

install_ghidra() {
  apt_install default-jdk || return 1
  local url dir
  url=$(fetch_latest_github_release "NationalSecurityAgency/ghidra" "_PUBLIC.*\\.zip" "src\\|debug")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve Ghidra URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_unzip_all "${url}" "${TOOLS_DIR}" || return 1
  dir=$(find "${TOOLS_DIR}" -maxdepth 1 -type d -name 'ghidra_*' | head -1)
  [ -n "${dir}" ] || { warn "Ghidra directory missing after extract"; return 1; }
  GHIDRA_DIR="${dir}"
  sudo ln -sf "${GHIDRA_DIR}/ghidraRun" "${OSINT_BIN}/ghidraRun"
}

install_pwndbg() {
  clone_or_update "https://github.com/pwndbg/pwndbg" "${PWNDBG_DIR}" || return 1
  ( cd "${PWNDBG_DIR}" && bash setup.sh ) || { warn "pwndbg setup failed"; return 1; }
  _LAST_INSTALL_METHOD="git"
}

section "Core Binary Analysis"

ensure_cmd radare2 apt_install radare2
ensure_cmd binwalk apt_install binwalk
ensure_cmd strace apt_install strace
ensure_cmd ltrace apt_install ltrace
ensure_cmd upx apt_install upx-ucl
ensure_cmd ghex apt_install ghex
ensure_cmd checksec apt_or_uv_tool_install checksec checksec checksec checksec

section "Rizin & Cutter"

ensure_artifact rizin "${RIZIN_DIR}" install_rizin
ensure_cmd cutter install_cutter

section "Ghidra & pwndbg"

if [ "${INSTALL_GHIDRA}" = true ]; then
  ensure_cmd ghidraRun install_ghidra
else
  log "Ghidra skipped (INSTALL_GHIDRA=${INSTALL_GHIDRA})"
fi

if [ "${INSTALL_PWNDBG}" = true ]; then
  ensure_dir "${PWNDBG_DIR}" install_pwndbg
else
  log "pwndbg skipped (INSTALL_PWNDBG=${INSTALL_PWNDBG})"
fi

section "Forensics & Steganography"

# binary -> apt package (they differ for several tools).
declare -A FORENSICS=(
  [foremost]="foremost"
  [scalpel]="scalpel"
  [exiftool]="libimage-exiftool-perl"
  [steghide]="steghide"
  [ddrescue]="gddrescue"
  [zbarimg]="zbar-tools"
  [stegseek]="stegseek"
  [ffmpeg]="ffmpeg"
  [mediainfo]="mediainfo"
  [sox]="sox"
  [convert]="imagemagick"
  [testdisk]="testdisk"
  [fls]="sleuthkit"
  [autopsy]="autopsy"
)
for bin in "${!FORENSICS[@]}"; do
  ensure_cmd "${bin}" apt_install "${FORENSICS[$bin]}"
done

log "Module 11: RE & Forensics complete."

module_finish "Module 11"
