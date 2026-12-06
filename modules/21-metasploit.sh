#!/usr/bin/env bash
# modules/21-metasploit.sh
# Module: Metasploit Framework (exploitation)
#
# Rapid7's APT repository is the normal install path, but its published index is
# currently inconsistent: the signed Release file advertises a size and SHA256
# that the CDN does not serve, so `apt-get update` against it aborts and the
# package cannot be resolved. This module therefore reads the .deb Filename and
# SHA256 out of the signed Packages index, downloads that exact file, verifies
# the checksum, and installs it.
#
# The packages are omnibus builds: they carry their own embedded Ruby and
# declare no APT dependencies, so nothing else has to be pinned.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/pkg.sh
source "${SCRIPT_DIR}/lib/pkg.sh"
# shellcheck source=lib/trap.sh
source "${SCRIPT_DIR}/lib/trap.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 21: Metasploit Framework"

# _msf_resolve
# Sets MSF_FILENAME and MSF_SHA256 from the signed Packages index. It runs in
# the current shell rather than a command substitution: a temp file registered
# inside $(...) is not seen by the module's EXIT trap and leaks.
MSF_FILENAME=""
MSF_SHA256=""

_msf_resolve() {
  local index tmp line want=0
  MSF_FILENAME=""
  MSF_SHA256=""
  index="${MSF_APT_BASE}/dists/lucid/main/binary-amd64/Packages"
  tmp="$(mktemp "${TMP_DIR}/msf-packages.XXXXXX")" || return 1
  register_tmp "${tmp}"
  if ! wget -q -O "${tmp}" "${index}"; then
    warn "Metasploit: could not fetch ${index}"
    return 1
  fi

  while IFS= read -r line; do
    case "${line}" in
      "Package: metasploit-framework") want=1 ;;
      "Filename: "*)
        if [ "${want}" -eq 1 ]; then
          case "${line}" in *pool/*.deb) MSF_FILENAME="${line#Filename: }" ;; esac
        fi
        ;;
      "SHA256: "*)
        if [ "${want}" -eq 1 ] && [ -z "${MSF_SHA256}" ]; then
          MSF_SHA256="${line#SHA256: }"
        fi
        ;;
      "")
        [ "${want}" -eq 1 ] && break
        ;;
    esac
  done < "${tmp}"

  if [ -z "${MSF_FILENAME}" ] || [ -z "${MSF_SHA256}" ]; then
    warn "Metasploit: signed index did not contain a usable package stanza"
    return 1
  fi
}

install_metasploit() {
  local url deb
  _msf_resolve || return 1
  url="${MSF_APT_BASE}/${MSF_FILENAME}"

  # The temp name keeps a .deb suffix: apt-get only treats the argument as a
  # local package when it does.
  deb="$(mktemp "${TMP_DIR}/metasploit-framework.XXXXXX.deb")" || return 1
  register_tmp "${deb}"

  log "Downloading $(basename "${MSF_FILENAME}")..."
  if ! wget -q --show-progress -O "${deb}" "${url}"; then
    warn "Metasploit: download failed from ${url}"
    return 1
  fi

  # Check the checksum from the signed index before handing the archive to
  # dpkg as root.
  if ! printf '%s  %s\n' "${MSF_SHA256}" "${deb}" | sha256sum -c --status -; then
    warn "Metasploit: SHA256 mismatch for $(basename "${MSF_FILENAME}")"
    return 1
  fi
  log "Metasploit: package checksum verified"

  _LAST_INSTALL_METHOD="apt"
  if ! apt_install "${deb}"; then
    return 1
  fi
  rm -f "${deb}"
}

section "Metasploit Framework"

ensure_cmd msfconsole install_metasploit
ensure_cmd msfvenom install_metasploit

echo ""
echo "====================================================================="
echo " ── Metasploit Post-Install Setup ────────────────────────────────────"
echo ""
echo "   First run:    msfconsole        (prompts to initialise the database)"
echo "   Database:     msfdb init        (optional; PostgreSQL-backed)"
echo "   Payload test: msfvenom -p linux/x64/exec CMD=/usr/bin/id -f elf -o /tmp/payload.elf"
echo ""
echo "   Updates:      re-run this module (a directly installed .deb is not"
echo "                 tracked by msfupdate)."
echo ""
echo "   The Social-Engineer Toolkit detected no Metasploit path earlier."
echo "   msfconsole now resolves from /usr/bin, so SET picks it up."
echo "====================================================================="

log "Module 21: Metasploit Framework complete."
module_finish "Module 21"
