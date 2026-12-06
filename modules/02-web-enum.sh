#!/usr/bin/env bash
# modules/02-web-enum.sh
# Phase 4 Module: Web Fuzzing, Fingerprinting & Crawling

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
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

banner "Module 02: Web Enumeration & Fuzzing"

install_feroxbuster() {
  local url
  url=$(fetch_latest_github_release "epi052/feroxbuster" "x86_64-linux-feroxbuster\\.zip")
  if [ -z "${url:-}" ]; then
    warn "Could not resolve feroxbuster release URL"
    return 1
  fi
  _LAST_INSTALL_METHOD="github"
  download_and_unzip "${url}" "${OSINT_BIN}" "feroxbuster"
}

install_kiterunner() {
  local dir="${TOOLS_DIR}/kiterunner"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/assetnote/kiterunner.git" "${dir}" || return 1
  build_in_dir "${dir}" build || return 1
  [ -f "${dir}/dist/kr" ] || { warn "kiterunner build produced no dist/kr"; return 1; }
  sudo ln -sf "${dir}/dist/kr" "${OSINT_BIN}/kr"
}

install_testssl() {
  local dir="${TOOLS_DIR}/testssl.sh"
  _LAST_ARTIFACT_DIR="${dir}"
  clone_or_update "https://github.com/drwetter/testssl.sh.git" "${dir}" || return 1
  [ -x "${dir}/testssl.sh" ] || { warn "testssl.sh script missing after clone"; return 1; }
  sudo tee "${OSINT_BIN}/testssl.sh" >/dev/null <<EOF || return 1
#!/usr/bin/env bash
exec "${dir}/testssl.sh" "\$@"
EOF
  sudo chmod +x "${OSINT_BIN}/testssl.sh"
  _LAST_INSTALL_METHOD="git"
}

install_sqlmap() {
  # Ubuntu's sqlmap package ships a `#!/usr/bin/env python` shebang but only
  # depends on python3, so the command exits 127 with "python: No such file"
  # on a host without the compat symlink. python-is-python3 provides it.
  apt_install python-is-python3 || return 1
  apt_install sqlmap
}

section "Web Fingerprinting & Scanning"

ensure_cmd whatweb apt_install whatweb
ensure_cmd ffuf apt_install ffuf
ensure_cmd sqlmap install_sqlmap
ensure_cmd nikto apt_install nikto
# vhost mode fuzzes the Host header, which path fuzzers (ffuf, feroxbuster)
# cannot do.
ensure_cmd gobuster go_install github.com/OJ/gobuster/v3
ensure_cmd feroxbuster install_feroxbuster
ensure_artifact testssl.sh "${TOOLS_DIR}/testssl.sh" install_testssl

section "ProjectDiscovery Tools"

ensure_cmd subfinder go_install github.com/projectdiscovery/subfinder/v2/cmd/subfinder
ensure_cmd nuclei go_install github.com/projectdiscovery/nuclei/v3/cmd/nuclei
ensure_cmd dnsx go_install github.com/projectdiscovery/dnsx/cmd/dnsx
ensure_cmd katana go_install github.com/projectdiscovery/katana/cmd/katana

# httpx shares a name with the Python/apt package, so resolve the Go binary
# explicitly instead of trusting `command -v`.
install_httpx() {
  if [ -x "${GOPATH}/bin/httpx" ]; then
    _LAST_INSTALL_METHOD="existing"
    return 0
  fi
  go_install github.com/projectdiscovery/httpx/cmd/httpx
}
ensure_artifact httpx "${GOPATH}/bin/httpx" install_httpx

section "Specialized Crawlers"

ensure_artifact kr "${TOOLS_DIR}/kiterunner" install_kiterunner

log "Module 02: Web enumeration tools complete."

module_finish "Module 02"
