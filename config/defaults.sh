#!/usr/bin/env bash
# config/defaults.sh
# All path, directory, and global flag constants.
#
# Every value is overridable from the environment so the installer can run
# from a non-canonical checkout or against an unprivileged test prefix:
#   TOOLS_DIR="$HOME/ctf-tools" bash install.sh --only web
#
# Nothing in this file may be hard-coded outside of a default assignment.

# Repo root, derived from this file's location so the checkout is movable.
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

TOOLS_DIR="${TOOLS_DIR:-/opt/tools}"
OSINT_BIN="${OSINT_BIN:-/usr/local/bin}"
MINIFORGE_DIR="${MINIFORGE_DIR:-/opt/miniforge3}"
WORDLISTS_DIR="${WORDLISTS_DIR:-/usr/share/wordlists}"
SECLISTS_DIR="${SECLISTS_DIR:-/usr/share/seclists}"
PAYLOADS_DIR="${PAYLOADS_DIR:-/usr/share/payloadsallthethings}"
POSTEXPLOIT_DIR="${POSTEXPLOIT_DIR:-${TOOLS_DIR}/post-exploit}"

MODULES_DIR="${MODULES_DIR:-${INSTALLER_DIR}/modules}"
LIB_DIR="${LIB_DIR:-${INSTALLER_DIR}/lib}"
MANAGERS_DIR="${MANAGERS_DIR:-${INSTALLER_DIR}/managers}"
VERIFY_DIR="${VERIFY_DIR:-${INSTALLER_DIR}/verify}"

# Install-state ledger and scratch space.
STATE_DIR="${STATE_DIR:-${INSTALLER_DIR}/.state}"
# Scratch defaults to the repo's cache directory, not /tmp. Several modules
# download and unpack multi-gigabyte archives (Ghidra, SecLists), and /tmp is
# commonly a RAM-backed tmpfs where a large download fills memory and fails.
TMP_DIR="${TMP_DIR:-${TMPDIR:-${INSTALLER_DIR}/.cache/tmp}}"

# Scratch and ledger directories are created on demand; every module needs
# TMP_DIR for mktemp before it does anything else.
mkdir -p "${TMP_DIR}" "${STATE_DIR}" 2>/dev/null || true

# Shell integration.
PROFILE_D="${PROFILE_D:-/etc/profile.d/ctf-tools.sh}"
SNMP_CONF="${SNMP_CONF:-/etc/snmp/snmp.conf}"

# User dotfiles written by modules/13-config.sh.
TMUX_CONF="${TMUX_CONF:-${HOME}/.tmux.conf}"
VIMRC="${VIMRC:-${HOME}/.vimrc}"
ZSHRC="${ZSHRC:-${HOME}/.zshrc}"

# Recon credential/config locations, written by modules/03-recon-passive.sh.
HARVESTER_CONF_DIR="${HARVESTER_CONF_DIR:-${HOME}/.theHarvester}"
AMASS_CONF_DIR="${AMASS_CONF_DIR:-${HOME}/.config/amass}"
CENSYS_CONF_DIR="${CENSYS_CONF_DIR:-${HOME}/.config/censys}"
if [ -z "${SHODAN_CONF_DIR:-}" ]; then
  if [ -d "${HOME}/.shodan" ]; then
    SHODAN_CONF_DIR="${HOME}/.shodan"
  else
    SHODAN_CONF_DIR="${HOME}/.config/shodan"
  fi
fi

# Toolchain locations (kept in sync with config/versions.sh and managers/).
GO_ROOT="${GO_ROOT:-/usr/local/go}"
GOPATH="${GOPATH:-${HOME}/go}"
CARGO_HOME="${CARGO_HOME:-${HOME}/.cargo}"
UV_BIN_DIR="${UV_BIN_DIR:-${HOME}/.local/bin}"
BREW_PREFIX="${BREW_PREFIX:-/home/linuxbrew/.linuxbrew}"

# Feature flags. Use := so an exported value from install.sh survives a
# re-source inside a child module.
INSTALL_GHIDRA="${INSTALL_GHIDRA:-true}"
INSTALL_PWNDBG="${INSTALL_PWNDBG:-true}"
MINIMAL="${MINIMAL:-false}"

# Version pins and upstream URLs live in config/versions.sh.
if [ -f "${INSTALLER_DIR}/config/versions.sh" ]; then
  # shellcheck source=config/versions.sh
  source "${INSTALLER_DIR}/config/versions.sh"
fi
