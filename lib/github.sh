#!/usr/bin/env bash
# lib/github.sh
# GitHub API release queries and archive download/extraction primitives.

# Used by the download helpers below; source it here so modules that only
# source lib/github.sh still have register_tmp available.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/trap.sh"

GITHUB_API_URL="${GITHUB_API_URL:-https://api.github.com}"
TMP_DIR="${TMP_DIR:-${TMPDIR:-/tmp}}"

fetch_latest_github_release() {
  local repo="$1" pattern="$2" exclude="${3:-__NO_EXCLUDE__}"
  local result
  result=$(wget -qO- "${GITHUB_API_URL}/repos/${repo}/releases/latest" 2>/dev/null \
    | grep '"browser_download_url"' \
    | grep -i "${pattern}" \
    | grep -v "${exclude}" \
    | head -1 \
    | cut -d '"' -f 4) || true
  printf '%s' "${result}"
}

# download_binary <url> <dest>
download_binary() {
  local url="$1" dest="$2" tmp
  tmp="$(mktemp "${TMP_DIR}/download_binary.XXXXXX")" || {
    warn "Failed to create a temporary file for ${dest}"
    return 1
  }
  register_tmp "${tmp}"
  log "Downloading binary from ${url} to ${dest}..."
  if wget -q --show-progress -O "${tmp}" "${url}"; then
    if sudo install -Dm755 "${tmp}" "${dest}"; then
      return 0
    fi
    warn "Failed to install ${tmp} to ${dest}"
    return 1
  fi
  warn "Failed to download ${url}"
  return 1
}

# run_remote_script <url>
# Fetch a vendor install script and execute it under sudo, from TMP_DIR.
run_remote_script() {
  local url="$1" tmp
  tmp="$(mktemp "${TMP_DIR}/ctf-script.XXXXXX.sh")" || return 1
  register_tmp "${tmp}"
  if wget -q --show-progress -O "${tmp}" "${url}"; then
    sudo bash "${tmp}" </dev/null
    return $?
  fi
  warn "Failed to download ${url}"
  return 1
}

# download_and_extract_tarxz_to <url> <dest_dir>
# Extract a .tar.xz archive's root into dest_dir (replacing it).
download_and_extract_tarxz_to() {
  local url="$1" dest_dir="$2" tmp_tar tmp_dir root
  tmp_tar="$(mktemp "${TMP_DIR}/ctf-dl.XXXXXX.tar.xz")" || return 1
  tmp_dir="$(mktemp -d "${TMP_DIR}/ctf-xz.XXXXXX")" || { rm -f "${tmp_tar}"; return 1; }
  register_tmp "${tmp_tar}"
  register_tmp "${tmp_dir}"
  if ! { wget -q --show-progress -O "${tmp_tar}" "${url}" && tar -xJf "${tmp_tar}" -C "${tmp_dir}"; }; then
    warn "Failed to download or extract ${url}"
    return 1
  fi
  # Archives usually contain a single top-level directory.
  root="$(find "${tmp_dir}" -mindepth 1 -maxdepth 1 -type d -print -quit 2>/dev/null)"
  [ -n "${root}" ] || root="${tmp_dir}"
  sudo rm -rf "${dest_dir}" \
    && sudo mkdir -p "$(dirname "${dest_dir}")" \
    && sudo mv "${root}" "${dest_dir}"
}

# download_and_extract_tarxz_all <url> <dest_dir>
# Extract every member of a .tar.xz into dest_dir. Use this when the archive
# has several top-level directories (bin/, lib/, share/, ...) instead of one
# wrapping directory; download_and_extract_tarxz_to would move only the first.
download_and_extract_tarxz_all() {
  local url="$1" dest_dir="$2" tmp_tar tmp_dir
  tmp_tar="$(mktemp "${TMP_DIR}/ctf-dl.XXXXXX.tar.xz")" || return 1
  tmp_dir="$(mktemp -d "${TMP_DIR}/ctf-xz.XXXXXX")" || { rm -f "${tmp_tar}"; return 1; }
  register_tmp "${tmp_tar}"
  register_tmp "${tmp_dir}"
  if ! { wget -q --show-progress -O "${tmp_tar}" "${url}" \
    && tar -xJf "${tmp_tar}" -C "${tmp_dir}"; }; then
    warn "Failed to download or extract ${url}"
    return 1
  fi
  sudo rm -rf "${dest_dir}" \
    && sudo mkdir -p "${dest_dir}" \
    && sudo cp -a "${tmp_dir}/." "${dest_dir}/"
}

# download_and_unzip_all <url> <dest_dir>
# Extract every member of a zip into dest_dir (archives that carry a tree).
download_and_unzip_all() {
  local url="$1" dest_dir="$2" tmp_zip
  tmp_zip="$(mktemp "${TMP_DIR}/ctf-dl.XXXXXX.zip")" || return 1
  register_tmp "${tmp_zip}"
  if wget -q --show-progress -O "${tmp_zip}" "${url}" \
    && sudo mkdir -p "${dest_dir}" \
    && sudo unzip -qo "${tmp_zip}" -d "${dest_dir}"; then
    return 0
  fi
  warn "Failed to download or unzip ${url}"
  return 1
}

# download_and_gunzip <url> <dest_file>
download_and_gunzip() {
  local url="$1" dest="$2" tmp out
  tmp="$(mktemp "${TMP_DIR}/ctf-dl.XXXXXX.gz")" || return 1
  register_tmp "${tmp}"
  if ! wget -q -O "${tmp}" "${url}"; then
    warn "Failed to download ${url}"
    return 1
  fi
  if ! gunzip -f "${tmp}"; then
    warn "Failed to gunzip ${url}"
    return 1
  fi
  out="${tmp%.gz}"
  if sudo install -Dm755 "${out}" "${dest}"; then
    rm -f "${out}"
    return 0
  fi
  warn "Failed to install ${out} to ${dest}"
  return 1
}

# _find_archive_member <dir> <name> -> absolute path or empty
_find_archive_member() {
  local dir="$1" name="$2"
  if [ -f "${dir}/${name}" ]; then
    printf '%s' "${dir}/${name}"
    return 0
  fi
  # -type f matters: archives such as cloudfox-linux-amd64.zip contain a
  # top-level directory with the same name as the binary inside it, and plain
  # `find -name` returns the directory first.
  find "${dir}" -maxdepth 3 -type f -name "${name}" -print -quit 2>/dev/null
}

# download_and_extract_tar <url> <dest_dir> <binary_name>
download_and_extract_tar() {
  local url="$1" dest_dir="$2" binary_name="$3"
  local tmp_tar tmp_dir member
  tmp_tar="$(mktemp "${TMP_DIR}/ctf-dl.XXXXXX.tar.gz")" || return 1
  tmp_dir="$(mktemp -d "${TMP_DIR}/ctf-extract.XXXXXX")" || { rm -f "${tmp_tar}"; return 1; }
  register_tmp "${tmp_tar}"
  register_tmp "${tmp_dir}"
  if wget -q --show-progress -O "${tmp_tar}" "${url}" \
    && tar -xzf "${tmp_tar}" -C "${tmp_dir}"; then
    member="$(_find_archive_member "${tmp_dir}" "${binary_name}")"
    if [ -n "${member}" ] && sudo install -Dm755 "${member}" "${dest_dir}/${binary_name}"; then
      return 0
    fi
    warn "Archive ${url} did not contain ${binary_name}"
  else
    warn "Failed to download or extract ${url}"
  fi
  return 1
}

# download_and_unzip <url> <dest_dir> <binary_name>
download_and_unzip() {
  local url="$1" dest_dir="$2" binary_name="$3"
  local tmp_zip tmp_dir member
  tmp_zip="$(mktemp "${TMP_DIR}/ctf-dl.XXXXXX.zip")" || return 1
  tmp_dir="$(mktemp -d "${TMP_DIR}/ctf-unzip.XXXXXX")" || { rm -f "${tmp_zip}"; return 1; }
  register_tmp "${tmp_zip}"
  register_tmp "${tmp_dir}"
  if wget -q --show-progress -O "${tmp_zip}" "${url}" \
    && unzip -qo "${tmp_zip}" -d "${tmp_dir}"; then
    member="$(_find_archive_member "${tmp_dir}" "${binary_name}")"
    if [ -n "${member}" ] && sudo install -Dm755 "${member}" "${dest_dir}/${binary_name}"; then
      return 0
    fi
    warn "Archive ${url} did not contain ${binary_name}"
  else
    warn "Failed to download or unzip ${url}"
  fi
  return 1
}
