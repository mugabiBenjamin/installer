#!/usr/bin/env bash
# managers/ruby.sh
# Ruby base installation, Gem management and user bin resolution.
#
# gem_install() lives in lib/pkg.sh; this file only bootstraps Ruby so the two
# cannot diverge by source order.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=config/defaults.sh
source "${SCRIPT_DIR}/config/defaults.sh"
# shellcheck source=lib/log.sh
source "${SCRIPT_DIR}/lib/log.sh"
# shellcheck source=lib/env.sh
source "${SCRIPT_DIR}/lib/env.sh"

ensure_gem() {
  if ! command -v gem >/dev/null 2>&1; then
    log "Installing Ruby and Gem dependencies..."
    sudo env DEBIAN_FRONTEND=noninteractive apt-get update -y </dev/null >/dev/null 2>&1 || true
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q ruby ruby-dev build-essential </dev/null \
      || { warn "Failed to install ruby core packages"; return 1; }
  fi
  return 0
}

gem_user_bin_path() {
  if command -v ruby >/dev/null 2>&1; then
    local gem_dir
    gem_dir=$(ruby -e 'puts Gem.user_dir' 2>/dev/null || true)
    if [ -n "${gem_dir:-}" ]; then
      export_path "${gem_dir}/bin"
    fi
  fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  ensure_gem || warn "Ruby bootstrap incomplete"
  gem_user_bin_path
fi
