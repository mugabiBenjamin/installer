#!/usr/bin/env bash
# modules/03-recon-passive.sh
# Phase 5 Module: Passive Intelligence & OSINT Reconnaissance

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/env.sh
source "${SCRIPT_DIR}/lib/env.sh"
# shellcheck source=lib/pkg.sh
source "${SCRIPT_DIR}/lib/pkg.sh"
# shellcheck source=lib/github.sh
source "${SCRIPT_DIR}/lib/github.sh"
# shellcheck source=lib/git.sh
source "${SCRIPT_DIR}/lib/git.sh"
# shellcheck source=managers/uv.sh
source "${SCRIPT_DIR}/managers/uv.sh"
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

banner "Module 03 (Passive): Reconnaissance & OSINT"

install_theharvester() {
  local dir="${TOOLS_DIR}/theHarvester"
  local py
  py="$(uv_python_for theHarvester)"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/laramies/theHarvester.git" "${dir}" || return 1
  # Upstream requires-python is >=3.14, newer than PYTHON_PIN, so provision the
  # per-tool interpreter before syncing.
  uv python install "${py}" || { warn "theHarvester: uv python install ${py} failed"; return 1; }
  ( cd "${dir}" && UV_PYTHON="${py}" uv sync ) \
    || { warn "theHarvester uv sync failed"; return 1; }
  sudo ln -sf "${dir}/.venv/bin/theHarvester" "${OSINT_BIN}/theHarvester" || return 1
}

install_spiderfoot() {
  local dir="${TOOLS_DIR}/spiderfoot"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/smicallef/spiderfoot.git" "${dir}" || return 1
  [ -f "${dir}/requirements.txt" ] || { warn "SpiderFoot: no requirements.txt"; return 1; }
  (
    cd "${dir}" || exit 1
    uv venv --clear --python "${PYTHON_PIN:-3.12}" .venv || exit 1
    # lxml 4.9.x has no standard wheel for newest Python versions.
    grep -q '^lxml' requirements.txt && sed -i '/^lxml/d' requirements.txt
    uv pip install --python .venv/bin/python "lxml>=4.9.2" --only-binary=:all: --no-cache \
      || warn "lxml binary wheel failed"
    uv pip install --python .venv/bin/python -r requirements.txt || exit 1
  ) || { warn "SpiderFoot: pip install failed"; return 1; }

  sudo tee "${OSINT_BIN}/spiderfoot" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
exec "${dir}/.venv/bin/python" "${dir}/sf.py" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/spiderfoot"
}

install_sherlock() {
  local dir="${TOOLS_DIR}/sherlock"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/sherlock-project/sherlock.git" "${dir}" || return 1
  ( cd "${dir}" && uv venv --clear --python "${PYTHON_PIN:-3.12}" .venv \
    && uv pip install --python .venv/bin/python -e . ) \
    || { warn "Sherlock: pip install failed"; return 1; }
  [ -x "${dir}/.venv/bin/sherlock" ] || { warn "Sherlock executable missing in .venv/bin"; return 1; }
  sudo ln -sf "${dir}/.venv/bin/sherlock" "${OSINT_BIN}/sherlock"
}

install_trufflehog() {
  local url
  url=$(fetch_latest_github_release "trufflesecurity/trufflehog" "trufflehog_.*_linux_amd64\\.tar\\.gz")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve Trufflehog release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_extract_tar "${url}" "${OSINT_BIN}" "trufflehog"
}

install_recon_ng() {
  _LAST_ARTIFACT_DIR="${TOOLS_DIR}/recon-ng"
  install_git_uv_tool "https://github.com/lanmaster53/recon-ng.git" \
    "${TOOLS_DIR}/recon-ng" "REQUIREMENTS" "recon-ng" "${OSINT_BIN}/recon-ng"
}

section "OSINT CLI Utilities"

ensure_cmd shodan uv_tool_install shodan shodan shodan
ensure_cmd censys uv_tool_install censys censys censys
ensure_cmd cloud_enum uv_tool_install cloud_enum "git+https://github.com/initstring/cloud_enum.git" cloud_enum
ensure_cmd holehe uv_tool_install holehe holehe holehe
ensure_cmd crosslinked uv_tool_install crosslinked crosslinked crosslinked

section "Complex OSINT Frameworks"

ensure_artifact theHarvester "${TOOLS_DIR}/theHarvester" install_theharvester
ensure_artifact spiderfoot "${TOOLS_DIR}/spiderfoot" install_spiderfoot
ensure_artifact recon-ng "${TOOLS_DIR}/recon-ng" install_recon_ng
ensure_artifact sherlock "${TOOLS_DIR}/sherlock" install_sherlock
ensure_cmd trufflehog install_trufflehog

section "Go Passive Recon Tools"

ensure_cmd assetfinder go_install github.com/tomnomnom/assetfinder
ensure_cmd waybackurls go_install github.com/tomnomnom/waybackurls
ensure_cmd chaos go_install github.com/projectdiscovery/chaos-client/cmd/chaos

section "Breach & Secret Scanning"

install_gitleaks() {
  local url
  # Assets switched from amd64 to x64 naming; accept both.
  url=$(fetch_latest_github_release "gitleaks/gitleaks" "linux_x64\\.tar\\.gz" "arm\\|x32")
  if [ -z "${url:-}" ]; then
    url=$(fetch_latest_github_release "gitleaks/gitleaks" "linux_amd64\\.tar\\.gz" "arm\\|x32")
  fi
  if [ -z "${url:-}" ]; then
    warn "Could not resolve gitleaks release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_extract_tar "${url}" "${OSINT_BIN}" "gitleaks"
}

ensure_cmd h8mail uv_tool_install h8mail h8mail h8mail
ensure_cmd gitleaks install_gitleaks

section "Configuration Templates"

load_env "${SCRIPT_DIR}/.env"

HARVESTER_CONF_FILE="${HARVESTER_CONF_DIR}/api-keys.yaml"
if [ ! -f "${HARVESTER_CONF_FILE}" ]; then
  log "Creating theHarvester api-keys.yaml from .env..."
  mkdir -p "${HARVESTER_CONF_DIR}"
  (
    umask 077
    cat <<EOF > "${HARVESTER_CONF_FILE}"
# Generated from .env by the installer. Edit .env instead of this file.
apikeys:
  shodan: "${SHODAN_API_KEY:-}"
  hunter: "${HUNTER_API_KEY:-}"
  securityTrails: "${SECURITYTRAILS_API_KEY:-}"
  fullhunt: "${FULLHUNT_API_KEY:-}"
EOF
  )
  chmod 600 "${HARVESTER_CONF_FILE}"
else
  log "theHarvester api-keys.yaml already exists — preserving"
fi

AMASS_CONF_FILE="${AMASS_CONF_DIR}/config.ini"
if [ ! -f "${AMASS_CONF_FILE}" ]; then
  log "Creating Amass config.ini from .env..."
  mkdir -p "${AMASS_CONF_DIR}"
  (
    umask 077
    {
      amass_has_creds=false
      echo "# Generated from .env by the installer. Edit .env instead of this file."
      if [ -n "${SHODAN_API_KEY:-}" ]; then
        amass_has_creds=true
        echo
        echo "[data_sources.Shodan]"
        echo "apikey = ${SHODAN_API_KEY}"
      fi
      if [ -n "${CENSYS_API_ID:-}" ] && [ -n "${CENSYS_API_SECRET:-}" ]; then
        amass_has_creds=true
        echo
        echo "[data_sources.Censys]"
        echo "apikey = ${CENSYS_API_ID}"
        echo "secret = ${CENSYS_API_SECRET}"
      fi
      if [ "$amass_has_creds" = false ]; then
        echo
        echo "# No Amass credentials were found in .env."
        echo "# Set SHODAN_API_KEY, CENSYS_API_ID, and CENSYS_API_SECRET, then remove this file and rerun."
      fi
    } > "${AMASS_CONF_FILE}"
  )
  chmod 600 "${AMASS_CONF_FILE}"
else
  log "Amass config.ini already exists — preserving"
fi

if [ -n "${SHODAN_API_KEY:-}" ]; then
  SHODAN_KEY_FILE="${SHODAN_CONF_DIR}/api_key"
  if [ ! -f "${SHODAN_KEY_FILE}" ]; then
    log "Writing Shodan CLI API key from .env..."
    mkdir -p "${SHODAN_CONF_DIR}"
    (umask 077; printf '%s\n' "${SHODAN_API_KEY}" > "${SHODAN_KEY_FILE}")
    chmod 600 "${SHODAN_KEY_FILE}"
  else
    log "Shodan CLI API key already exists — preserving"
  fi
fi

if [ -n "${CENSYS_API_ID:-}" ] || [ -n "${CENSYS_API_SECRET:-}" ] || [ -n "${CENSYS_ASM_API_KEY:-}" ]; then
  CENSYS_CONF_FILE="${CENSYS_CONF_DIR}/censys.cfg"
  if [ ! -f "${CENSYS_CONF_FILE}" ]; then
    log "Writing Censys CLI config from .env..."
    mkdir -p "${CENSYS_CONF_DIR}"
    (
      umask 077
      cat <<EOF > "${CENSYS_CONF_FILE}"
[DEFAULT]
api_id = ${CENSYS_API_ID:-}
api_secret = ${CENSYS_API_SECRET:-}
asm_api_key = ${CENSYS_ASM_API_KEY:-}
color = auto
EOF
    )
    chmod 600 "${CENSYS_CONF_FILE}"
  else
    log "Censys CLI config already exists — preserving"
  fi
fi

log "Module 03 (Passive): Recon tools complete."

module_finish "Module 03"
