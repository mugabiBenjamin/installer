#!/usr/bin/env bash
# modules/19-cloud-posture.sh
# Module: Container & Cloud Posture Scanning
#
# Complements 18-cloud-identity: that module answers "what can this identity
# do", this one answers "what is exposed and misconfigured" across images,
# registries, Kubernetes clusters, and cloud accounts.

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
# shellcheck source=managers/uv.sh
source "${SCRIPT_DIR}/managers/uv.sh"
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 19: Container & Cloud Posture"

install_trivy() {
  local url
  # No `$` anchor: the pretty-printed JSON line ends with `",` so an anchored
  # pattern never matches.
  url=$(fetch_latest_github_release "aquasecurity/trivy" "Linux-64bit\\.tar\\.gz" "rpm\\|sigstore")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve trivy release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  # trivy is not published to the Go module proxy; the release archive ships a
  # single static binary at the archive root.
  download_and_extract_tar "${url}" "${OSINT_BIN}" "trivy"
}

section "Container & Image Scanning"

# Scans images, filesystems, and repositories for vulnerabilities, secrets, and
# misconfiguration from one binary.
ensure_cmd trivy install_trivy

section "Kubernetes"

# Actively probes a cluster for unauthenticated exposure and weak config.
ensure_cmd kube-hunter uv_tool_install kube-hunter kube-hunter kube-hunter

# Offline posture checks against manifests and live clusters.
#
# kubescape cannot be built with `go install`: its go.mod carries replace
# directives, which the module proxy rejects for non-main modules. The release
# binary is the supported install path.
install_kubescape() {
  local url
  url=$(fetch_latest_github_release "kubescape/kubescape" "linux_amd64" "sbom\\|sha256\\|\\.sig\\|darwin\\|windows")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve kubescape release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_binary "${url}" "${OSINT_BIN}/kubescape"
}
ensure_cmd kubescape install_kubescape

section "Cloud Posture"

# Multi-cloud configuration auditor (AWS, Azure, GCP, Aliyun, OCI). The entry
# point is named `scout`, not `scoutsuite`.
ensure_cmd scout uv_tool_install scoutsuite scoutsuite scout

echo ""
echo "====================================================================="
echo " ── Container & Cloud Posture Usage ──────────────────────────────────"
echo "   Image:      trivy image <image>            (vulns, secrets, config)"
echo "   Filesystem: trivy fs --security-checks vuln,secret,config ."
echo "   Registry:   trivy repo <registry/repo>"
echo "   Kubernetes: kube-hunter --remote <host>"
echo "               kubescape scan framework nsa"
echo "   Cloud:      scout aws | scout azure | scout gcp"
echo ""
echo "   kubectl is not installed: no Ubuntu package exists and it requires"
echo "   adding Kubernetes' apt repository. Install it separately for live"
echo "   cluster work; kubescape and kube-hunter do not need it."
echo "====================================================================="

log "Module 19: Container and cloud posture tools complete."
module_finish "Module 19"
