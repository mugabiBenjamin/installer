#!/usr/bin/env bash
# lib/pkg.sh
# Package manager wrappers, idempotency guards, and install-state recording.
#
# Contract:
#   * Every wrapper here returns non-zero when the install actually failed.
#     Callers (modules) contain no `set -e`, so a failure produces a warning
#     and the module continues, but the ledger records the truth.
#   * ensure_cmd / ensure_artifact / ensure_dir are the only entry points
#     modules use. They probe state, run the installer, probe again, and write
#     a record to lib/state.sh on every attempt, success or failure.

PKG_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/state.sh
source "${PKG_LIB_DIR}/state.sh"
# shellcheck source=lib/trap.sh
source "${PKG_LIB_DIR}/trap.sh"

# Wrappers set these so ensure_cmd can attribute the install.
_LAST_INSTALL_METHOD=""
_LAST_ARTIFACT_DIR=""

# Counts failed installs so a module cannot report success while tools are
# missing. Modules end with module_finish.
PKG_FAILURES=0

_pkg_failed() { PKG_FAILURES=$((PKG_FAILURES + 1)); }

# module_finish <label>
# Quiet on success (the module already logged completion); returns non-zero
# when any ensure_* call in this module failed.
module_finish() {
  local label="${1:-module}"
  if [ "${PKG_FAILURES:-0}" -gt 0 ]; then
    warn "${label}: ${PKG_FAILURES} tool(s) failed to install — see warnings above"
    return 1
  fi
  return 0
}

_pkg_record() {
  # _pkg_record <tool> <status> <method> <exit> <artifact>
  local tool="$1" status="$2" method="$3" rc="$4" artifact="$5" version=""
  [ "$status" = "OK" ] && version="$(state_capture_version "${tool}")"
  state_write "${tool}" "${status}" "${method}" "${rc}" "${artifact}" "" "${version}"
}

# ---------------------------------------------------------------- wrappers

apt_update() {
  _LAST_INSTALL_METHOD="apt"
  sudo env DEBIAN_FRONTEND=noninteractive apt-get update -y </dev/null
}

apt_upgrade() {
  _LAST_INSTALL_METHOD="apt"
  sudo env DEBIAN_FRONTEND=noninteractive apt-get upgrade -y </dev/null
}

apt_install() {
  local pkg="$1" log_file rc
  _LAST_INSTALL_METHOD="apt"

  # Capture the output so a credential failure is not misreported as a missing
  # package. Both leave apt with a non-zero exit, but only one is retryable by
  # re-authenticating.
  log_file="$(mktemp "${TMP_DIR}/apt.XXXXXX.log")" || return 1
  register_tmp "${log_file}"
  sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q "${pkg}" \
    </dev/null >"${log_file}" 2>&1
  rc=$?

  if [ "${rc}" -eq 0 ]; then
    log "apt: $pkg installed"
    return 0
  fi

  if grep -qiE 'interactive authentication required|no tty present|a terminal is required' "${log_file}"; then
    warn "apt: $pkg not installed — sudo credentials are missing (run 'sudo -v' first)"
    return 1
  fi
  if grep -qiE 'Unable to locate package|has no installation candidate' "${log_file}"; then
    warn "apt: $pkg is not available in the configured repositories"
    return 1
  fi
  warn "apt: failed to install $pkg (exit ${rc}, see ${log_file})"
  return 1
}

apt_or_uv_tool_install() {
  # apt_or_uv_tool_install <apt_pkg> <name> <pypi_pkg> <binary>
  local apt_pkg="$1"; shift
  if apt_install "${apt_pkg}"; then
    _LAST_INSTALL_METHOD="apt"
    return 0
  fi
  uv_tool_install "$@"
}

apt_or_gem_install() {
  # apt_or_gem_install <apt_pkg> <gem>
  local apt_pkg="$1" gem="$2"
  if apt_install "${apt_pkg}"; then
    _LAST_INSTALL_METHOD="apt"
    return 0
  fi
  gem_install "${gem}"
}

brew_install() {
  local pkg="$1"
  _LAST_INSTALL_METHOD="brew"
  if ! command -v brew >/dev/null 2>&1; then
    warn "brew not available; skipping $pkg"
    return 1
  fi
  if brew list --formula "$pkg" &>/dev/null; then
    warn "brew: $pkg already installed — upgrading..."
    brew upgrade "$pkg" 2>/dev/null || true
    return 0
  fi
  if brew install "$pkg"; then
    log "brew: $pkg installed"
    return 0
  fi
  warn "brew: failed to install $pkg"
  return 1
}

cargo_install() {
  local pkg="$1"
  _LAST_INSTALL_METHOD="cargo"
  if ! command -v cargo >/dev/null 2>&1; then
    warn "cargo not available; skipping $pkg"
    return 1
  fi
  if cargo install "$pkg" --locked; then
    log "cargo: $pkg installed/updated"
    return 0
  fi
  warn "cargo: failed to install $pkg"
  return 1
}

go_install() {
  local pkg="$1" attempt log_file rc
  _LAST_INSTALL_METHOD="go"
  if ! command -v go >/dev/null 2>&1; then
    warn "go not available; skipping $pkg"
    return 1
  fi

  # Module downloads occasionally fail instantly against the Go proxy without
  # emitting a compiler error, then succeed on retry. Retry once, but record
  # the failure honestly if both attempts fail.
  for attempt in 1 2; do
    log_file="$(mktemp "${TMP_DIR}/go-install.XXXXXX.log")" || return 1
    register_tmp "${log_file}"
    go install "${pkg}@latest" >"${log_file}" 2>&1
    rc=$?
    if [ "${rc}" -eq 0 ]; then
      log "go install: $pkg done"
      return 0
    fi
    if [ "${attempt}" -eq 1 ]; then
      warn "go install: $pkg failed (exit ${rc}) — retrying once"
    fi
  done

  warn "go install: failed for $pkg after 2 attempts (see ${log_file})"
  tail -5 "${log_file}" | sed 's/^/    /'
  return 1
}

gem_install() {
  local pkg="$1"
  _LAST_INSTALL_METHOD="gem"
  if ! command -v gem >/dev/null 2>&1; then
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q ruby ruby-dev build-essential </dev/null || true
  fi
  # Native gems such as readline-ext need a readline or libedit header.
  if [ ! -f /usr/include/readline/readline.h ] && [ ! -f /usr/include/editline/readline.h ]; then
    log "Installing readline headers for native Ruby gems..."
    if ! sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -q libreadline-dev libedit-dev </dev/null; then
      warn "gem: could not install readline headers; native extensions may fail"
    fi
  fi
  if sudo gem install "$pkg" </dev/null; then
    log "gem: $pkg installed"
    return 0
  fi
  warn "gem: failed to install $pkg"
  return 1
}

mamba_install() {
  local pkg="$1" channel="${2:-conda-forge}"
  _LAST_INSTALL_METHOD="mamba"
  if ! command -v mamba >/dev/null 2>&1; then
    warn "mamba not available; skipping $pkg"
    return 1
  fi
  if mamba install -n base -c "${channel}" -y "$pkg"; then
    log "mamba: $pkg installed"
    return 0
  fi
  warn "mamba: failed to install $pkg"
  return 1
}

uv_python_for() {
  # uv_python_for <tool> -> interpreter version for that tool
  local tool="$1"
  if declare -p TOOL_PYTHON_PIN >/dev/null 2>&1 && [ -n "${TOOL_PYTHON_PIN[$tool]:-}" ]; then
    printf '%s' "${TOOL_PYTHON_PIN[$tool]}"
    return 0
  fi
  printf '%s' "${PYTHON_PIN:-3.12}"
}

# _uv_tool_repair <venv_dir> <binary>
# Some legacy tools still import pkg_resources, which uv venvs do not include.
# Detect it from the probe output and add the compatibility setuptools.
_uv_tool_repair() {
  local venv_dir="$1" binary="$2" out
  [ -x "${venv_dir}/bin/${binary}" ] || return 0
  out="$(timeout 10 "${venv_dir}/bin/${binary}" --version </dev/null 2>&1 || true)"
  case "${out}" in
    *pkg_resources*)
      warn "${binary}: legacy pkg_resources import — installing setuptools<81"
      uv pip install --python "${venv_dir}/bin/python" 'setuptools<81' \
        || warn "${binary}: setuptools compatibility install failed"
      ;;
  esac
}

uv_tool_install() {
  # uv_tool_install <name> <pkg> <binary> [link_name]
  local name="$1" pkg="$2" binary="$3" link_name="${4:-$3}"
  local tool_dir="${TOOLS_DIR}/${name}"
  local py
  py="$(uv_python_for "${name}")"

  _LAST_INSTALL_METHOD="uv"
  _LAST_ARTIFACT_DIR="${tool_dir}"

  if ! command -v uv >/dev/null 2>&1; then
    warn "uv not available; skipping ${name}"
    return 1
  fi

  log "Installing ${name} via uv..."
  sudo mkdir -p "${tool_dir}" || return 1
  sudo chown "$USER":"$USER" "${tool_dir}" || return 1

  if uv venv --clear --python "${py}" "${tool_dir}/.venv" \
    && uv pip install --python "${tool_dir}/.venv/bin/python" "${pkg}" \
    && sudo ln -sf "${tool_dir}/.venv/bin/${binary}" "${OSINT_BIN}/${link_name}"; then
    _uv_tool_repair "${tool_dir}/.venv" "${binary}"
    log "${name} installed (${OSINT_BIN}/${link_name})"
    return 0
  fi
  warn "${name}: uv install failed"
  return 1
}

uv_venv_create() {
  # uv_venv_create <dir> [venv_name] [tool]
  local dir="$1" venv="${2:-.venv}" tool="${3:-}"
  local py
  py="$(uv_python_for "${tool}")"
  ( cd "${dir}" && uv venv --clear --python "${py}" "${venv}" )
}

uv_pip_install_in() {
  # uv_pip_install_in <dir> <pip args...> ; installs into <dir>/.venv
  local dir="$1"; shift
  ( cd "${dir}" && uv pip install --python .venv/bin/python "$@" )
}

# ensure_file <path> <installer...>
# For downloaded artifacts that are not PATH binaries (post-exploit scripts).
ensure_file() {
  local file="$1"; shift
  local installer="${1:-unknown}"
  local key="file:${file}" rc

  if [ -f "${file}" ] && [ -s "${file}" ]; then
    state_write "${key}" OK existing 0 "$(dirname "${file}")" "" ""
    warn "${file} already present — skipping"
    return 0
  fi

  _LAST_INSTALL_METHOD=""
  _LAST_ARTIFACT_DIR="$(dirname "${file}")"
  log "Fetching ${file}..."
  "$@"
  rc=$?
  local method="${_LAST_INSTALL_METHOD:-${installer}}"

  if [ -f "${file}" ] && [ -s "${file}" ]; then
    state_write "${key}" OK "${method}" 0 "$(dirname "${file}")" "" ""
    return 0
  fi
  state_write "${key}" ABSENT "${method}" "${rc}" "$(dirname "${file}")" "download failed" ""
  _pkg_failed
  warn "${file}: download failed"
  return 1
}

# ---------------------------------------------------------------- guards

# ensure_cmd <cmd> <installer...>
ensure_cmd() {
  local cmd="$1"; shift
  local installer="${1:-unknown}"
  local status rc

  status="$(state_probe "${cmd}")"
  if [ "${status}" = "OK" ]; then
    _pkg_record "${cmd}" OK existing 0 "${_LAST_ARTIFACT_DIR}"
    warn "$cmd already installed — skipping"
    return 0
  fi
  if [ "${status}" = "BROKEN" ]; then
    warn "$cmd is present but its probe failed — reinstalling"
  elif [ "${status}" = "ABSENT" ] && state_has_record "${cmd}" \
    && [ "$(state_status "${cmd}")" = "PARTIAL" ]; then
    warn "$cmd was left PARTIAL by a previous run — retrying"
  fi

  _LAST_INSTALL_METHOD=""
  _LAST_ARTIFACT_DIR=""
  log "Installing $cmd..."
  "$@"
  rc=$?

  local method="${_LAST_INSTALL_METHOD:-${installer}}"
  local artifact="${_LAST_ARTIFACT_DIR}"

  if [ "${rc}" -ne 0 ]; then
    local new_status="PARTIAL"
    if command -v "${cmd}" >/dev/null 2>&1; then
      new_status="$(state_probe "${cmd}")"
      [ "${new_status}" = "OK" ] && new_status="BROKEN"
    fi
    _pkg_record "${cmd}" "${new_status}" "${method}" "${rc}" "${artifact}"
    _pkg_failed
    warn "$cmd: install attempt failed (exit ${rc})"
    return "${rc}"
  fi

  status="$(state_probe "${cmd}")"
  _pkg_record "${cmd}" "${status}" "${method}" 0 "${artifact}"
  if [ "${status}" = "OK" ]; then
    log "$cmd installed"
    return 0
  fi
  _pkg_failed
  warn "$cmd: installer reported success but the tool is ${status}"
  return 1
}

# ensure_artifact <cmd> <artifact_dir> <installer...>
# Like ensure_cmd, but a present artifact dir without the binary is PARTIAL
# rather than ABSENT, and a failed attempt preserves that distinction.
ensure_artifact() {
  local cmd="$1" artifact="$2"; shift 2
  local installer="${1:-unknown}"
  local status rc before

  before="$(state_status "${cmd}")"
  status="$(state_probe "${cmd}")"
  if [ "${status}" = "OK" ]; then
    _pkg_record "${cmd}" OK existing 0 "${artifact}"
    warn "$cmd already installed — skipping"
    return 0
  fi

  if [ "${status}" = "ABSENT" ] && [ -e "${artifact}" ]; then
    warn "$cmd: artifact ${artifact} exists but binary is missing — reinstalling"
  elif [ "${before}" = "PARTIAL" ] || [ "${before}" = "BROKEN" ]; then
    warn "$cmd: previous state ${before} — reinstalling"
  fi

  _LAST_INSTALL_METHOD=""
  _LAST_ARTIFACT_DIR="${artifact}"
  log "Installing $cmd..."
  "$@"
  rc=$?

  local method="${_LAST_INSTALL_METHOD:-${installer}}"

  if [ "${rc}" -ne 0 ]; then
    local new_status="PARTIAL"
    if command -v "${cmd}" >/dev/null 2>&1; then
      new_status="$(state_probe "${cmd}")"
      [ "${new_status}" = "OK" ] && new_status="BROKEN"
    fi
    _pkg_record "${cmd}" "${new_status}" "${method}" "${rc}" "${artifact}"
    _pkg_failed
    warn "$cmd: install attempt failed (exit ${rc})"
    return "${rc}"
  fi

  status="$(state_probe "${cmd}")"
  if [ "${status}" = "ABSENT" ] && [ -e "${artifact}" ]; then
    status="PARTIAL"
  fi
  _pkg_record "${cmd}" "${status}" "${method}" 0 "${artifact}"
  if [ "${status}" = "OK" ]; then
    log "$cmd installed"
    return 0
  fi
  _pkg_failed
  warn "$cmd: installer finished but the tool is ${status}"
  return 1
}

# ensure_dir <dir> <installer...>
# For artifacts that are not a PATH binary (wordlists, exploit databases).
ensure_dir() {
  local dir="$1"; shift
  local installer="${1:-unknown}"
  local key="dir:${dir}" rc before

  # A non-empty directory is normally "installed", but a directory left by a
  # failed attempt (PARTIAL/BROKEN record) is not, and must be retried.
  before="$(state_status "${key}")"
  if [ -d "${dir}" ] && [ -n "$(ls -A "${dir}" 2>/dev/null)" ] \
    && [ "${before}" != "PARTIAL" ] && [ "${before}" != "BROKEN" ]; then
    state_write "${key}" OK existing 0 "${dir}" "" ""
    warn "${dir} already populated — skipping"
    return 0
  fi
  [ -d "${dir}" ] && [ -n "$(ls -A "${dir}" 2>/dev/null)" ] \
    && warn "${dir}: previous state ${before} — retrying"

  _LAST_INSTALL_METHOD=""
  _LAST_ARTIFACT_DIR="${dir}"
  log "Populating ${dir}..."
  "$@"
  rc=$?
  local method="${_LAST_INSTALL_METHOD:-${installer}}"

  if [ "${rc}" -eq 0 ] && [ -d "${dir}" ] && [ -n "$(ls -A "${dir}" 2>/dev/null)" ]; then
    state_write "${key}" OK "${method}" 0 "${dir}" "" ""
    log "${dir} populated"
    return 0
  fi
  state_write "${key}" PARTIAL "${method}" "${rc}" "${dir}" "artifact incomplete" ""
  _pkg_failed
  warn "${dir}: population failed (exit ${rc})"
  [ "${rc}" -eq 0 ] && return 1
  return "${rc}"
}
