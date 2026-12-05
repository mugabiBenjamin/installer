#!/usr/bin/env bash
# modules/18-cloud-identity.sh
# Module: Cloud Identity & Credential Enumeration (AWS, Azure)
#
# For assessments where you hold a key, token, or low-privilege principal:
# what can this identity do, what else can it reach, and how do you pivot.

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

banner "Module 18: Cloud Identity & Credential Enumeration"

install_cloudfox() {
  local url
  url=$(fetch_latest_github_release "BishopFox/cloudfox" "linux-amd64\\.zip" "386\\|arm")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve cloudfox release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  # cloudfox is not published to the Go module proxy, so the release archive is
  # the only install path.
  download_and_unzip "${url}" "${OSINT_BIN}" "cloudfox"
}

install_enumerate_iam() {
  local dir="${TOOLS_DIR}/enumerate-iam"
  _LAST_ARTIFACT_DIR="${dir}"
  # Upstream ships no requirements file; it imports boto3 directly.
  install_git_uv_tool "https://github.com/andresriancho/enumerate-iam.git" \
    "${dir}" "" "enumerate-iam.py" "${OSINT_BIN}/enumerate-iam" "boto3"
}

install_azurehound() {
  local url
  url=$(fetch_latest_github_release "SpecterOps/AzureHound" "linux_amd64\\.zip" "darwin\\|arm\\|sha256")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve AzureHound release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_unzip "${url}" "${OSINT_BIN}" "azurehound"
}

install_azure_cli() {
  # Microsoft does not publish azure-cli to the Ubuntu archive.
  if ! run_remote_script "${AZURE_CLI_INSTALL_URL}"; then
    warn "Azure CLI installer encountered errors"
    return 1
  fi
  _LAST_INSTALL_METHOD="vendor-script"
}

section "AWS"

ensure_cmd aws apt_install awscli
ensure_cmd pacu uv_tool_install pacu pacu pacu
ensure_artifact enumerate-iam "${TOOLS_DIR}/enumerate-iam" install_enumerate_iam
ensure_cmd cloudfox install_cloudfox

section "Azure"

ensure_cmd az install_azure_cli
ensure_cmd azurehound install_azurehound
# ROADtools is the maintained Azure AD / Entra ID reconnaissance stack.
ensure_cmd roadrecon uv_tool_install roadrecon roadrecon roadrecon
ensure_cmd roadtx uv_tool_install roadtx roadtx roadtx

echo ""
echo "====================================================================="
echo " ── Cloud Identity Post-Install ──────────────────────────────────────"
echo "   AWS:   aws configure            (or export AWS_ACCESS_KEY_ID etc.)"
echo "          pacu                     (interactive exploitation shell)"
echo "          enumerate-iam <key> <secret>"
echo "          cloudfox aws --profile <name> all-checks"
echo ""
echo "   Azure: az login"
echo "          roadrecon auth -u <user> -p <pass>"
echo "          roadrecon gather && roadrecon gui"
echo "          azurehound -u <user> -p <pass> -t <tenant-id> -j out.json"
echo ""
echo "   GCP is not covered: google-cloud-cli has no Ubuntu package and"
echo "   requires adding Google's apt repository. Install it separately if"
echo "   the engagement needs it."
echo "====================================================================="

log "Module 18: Cloud identity tools complete."
module_finish "Module 18"
