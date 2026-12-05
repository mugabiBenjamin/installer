#!/usr/bin/env bash
# modules/20-social-engineering.sh
# Module: Social Engineering & Phishing Infrastructure
#
# Authorised engagement tooling only. Every tool here needs a target consenting
# in writing, its own domain, and TLS certificates; nothing in this module
# starts a listener or sends mail on its own.
#
# This category is excluded from ALL_CATEGORIES and from default verification.
# Enable it explicitly with --only socialeng.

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

banner "Module 20: Social Engineering & Phishing"

GOPHISH_DIR="${TOOLS_DIR}/gophish"
EVILGINX_DIR="${TOOLS_DIR}/evilginx"

# gophish ships a binary plus a static/ tree it serves, so it must run from its
# install directory rather than from PATH.
install_gophish() {
  local url
  url=$(fetch_latest_github_release "gophish/gophish" "linux-64bit\\.zip" "32bit\\|osx\\|windows")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve gophish release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_unzip_all "${url}" "${GOPHISH_DIR}" || return 1
  # Release zips store 0644, so the exec bit is not preserved. Operators also
  # edit config.json and the static/ tree, so hand them ownership.
  sudo chmod +x "${GOPHISH_DIR}/gophish" || { warn "gophish binary missing after extract"; return 1; }
  sudo chown -R "$USER":"$USER" "${GOPHISH_DIR}"

  sudo rm -f "${OSINT_BIN}/gophish"
  sudo tee "${OSINT_BIN}/gophish" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
# gophish serves ./static relative to its working directory.
cd "${GOPHISH_DIR}" || exit 1
exec "${GOPHISH_DIR}/gophish" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/gophish"
}

# evilginx2 loads phishlets/ and redirectors/ from its working directory.
install_evilginx() {
  local url
  url=$(fetch_latest_github_release "kgretzky/evilginx2" "linux-64bit\\.zip" "windows\\|arm")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve evilginx release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_unzip_all "${url}" "${EVILGINX_DIR}" || return 1
  sudo chmod +x "${EVILGINX_DIR}/evilginx" || { warn "evilginx binary missing after extract"; return 1; }
  sudo chown -R "$USER":"$USER" "${EVILGINX_DIR}"
  # Phishlets and redirectors belong to the operator and are frequently added
  # by hand, so never overwrite a directory that already has content.
  sudo rm -f "${OSINT_BIN}/evilginx"
  sudo tee "${OSINT_BIN}/evilginx" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
if [ "\$(id -u)" -ne 0 ]; then
  echo "evilginx must run as root: sudo evilginx" >&2
  exit 1
fi
cd "${EVILGINX_DIR}" || exit 1
exec "${EVILGINX_DIR}/evilginx" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/evilginx"
}

section "Phishing Frameworks"

ensure_artifact gophish "${GOPHISH_DIR}" install_gophish
ensure_artifact evilginx "${EVILGINX_DIR}" install_evilginx

section "Social-Engineer Toolkit"

# SET is installed from source: it is not on PyPI, and its setup.py declares
# the console script. It requires root at runtime, so wrap it with sudo.
install_set() {
  local dir="${TOOLS_DIR}/set"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/trustedsec/social-engineer-toolkit.git" "${dir}" || return 1
  [ -f "${dir}/setup.py" ] || { warn "SET setup.py missing after clone"; return 1; }

  uv_venv_create "${dir}" || { warn "SET: uv venv failed"; return 1; }
  uv_pip_install_in "${dir}" -e . || { warn "SET: uv pip install failed"; return 1; }

  sudo rm -f "${OSINT_BIN}/setoolkit"
  sudo tee "${OSINT_BIN}/setoolkit" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
if [ "\$(id -u)" -ne 0 ]; then
  echo "SET must run as root: sudo setoolkit" >&2
  exit 1
fi
# SET resolves src/core/config.baseline and its module tree relative to the
# current directory, so it has to start inside the checkout.
cd "${dir}" || exit 1
exec "${dir}/.venv/bin/setoolkit" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/setoolkit"
  _LAST_INSTALL_METHOD="uv"
}
ensure_artifact setoolkit "${TOOLS_DIR}/set" install_set

section "Mail Testing"

# swaks is the standard SMTP conversation tester: delivery checks, relay
# probing, and header manipulation before a campaign launches.
ensure_cmd swaks apt_install swaks

echo ""
echo "====================================================================="
echo " ── Social Engineering Setup Checklist ───────────────────────────────"
echo "   Authorisation: written scope covering the target, the sender domain,"
echo "   and the hosting provider before anything is served."
echo ""
echo "   gophish:  sudo gophish      (admin UI on https://127.0.0.1:3333)"
echo "             Read the generated admin password from the startup banner."
echo "   evilginx: sudo evilginx -p <phishlets-dir>"
echo "             ${EVILGINX_DIR}/phishlets holds only the example phishlet."
echo "   SET:      sudo setoolkit"
echo "   SMTP:     swaks --to <target> --server <host> --tls"
echo ""
echo "   Nothing here is started automatically and no mail is sent."
echo "====================================================================="

log "Module 20: Social engineering tools complete."
module_finish "Module 20"
