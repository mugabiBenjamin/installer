#!/usr/bin/env bash
# managers/golang.sh
# Go compiler installer, GOPATH initialization, and PATH priority setup.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/env.sh
source "${SCRIPT_DIR}/lib/env.sh"
# shellcheck source=lib/trap.sh
source "${SCRIPT_DIR}/lib/trap.sh"

install_golang() {
  log "Setting up Go (latest)..."
  local version
  version=$(curl -fsSL "${GO_VERSION_URL}" | head -1) || true

  if [ -z "${version:-}" ]; then
    warn "Could not resolve latest Go version — skipping Go install"
    return 1
  fi

  local installed_version=""
  if [ -x "${GO_ROOT}/bin/go" ]; then
    installed_version=$("${GO_ROOT}/bin/go" version 2>/dev/null | awk '{print $3}')
  fi

  if [ "${installed_version:-}" != "${version}" ]; then
    log "Installing Go ${version}..."
    local tmp_go url
    tmp_go="$(mktemp "${TMP_DIR}/go.XXXXXX.tar.gz")" || return 1
    register_tmp "${tmp_go}"
    # shellcheck disable=SC2059
    url="$(printf "${GO_DOWNLOAD_URL_TEMPLATE}" "${version}")"
    if ! { wget -q --show-progress -O "${tmp_go}" "${url}" \
      && sudo rm -rf "${GO_ROOT}" \
      && sudo tar -C "$(dirname "${GO_ROOT}")" -xzf "${tmp_go}"; }; then
      warn "Failed to extract and install Go"
      return 1
    fi
  else
    log "Go ${version} already installed — skipping."
  fi

  if [ ! -x "${GO_ROOT}/bin/go" ]; then
    err "Go installation failed — ${GO_ROOT}/bin/go not found. Cannot continue."
  fi

  export GOPATH
  mkdir -p "${GOPATH}/bin" || true

  export_path "${GO_ROOT}/bin"
  export_path "${GOPATH}/bin"
  persist_line 'GOPATH=' 'export GOPATH="${HOME}/go"'
  return 0
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  install_golang
fi
