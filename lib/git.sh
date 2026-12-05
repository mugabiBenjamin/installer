#!/usr/bin/env bash
# lib/git.sh
# Git repository management and uv python environment tool wrappers.

clone_or_update() {
  local repo_url="$1" dest_dir="$2"
  if [ ! -d "${dest_dir}/.git" ]; then
    if [ -n "$(ls -A "${dest_dir}" 2>/dev/null)" ]; then
      warn "${dest_dir} exists but is not a git checkout — leaving it alone"
      return 1
    fi
    git clone "${repo_url}" "${dest_dir}" || { warn "Failed to clone ${repo_url}"; return 1; }
  else
    git -C "${dest_dir}" pull --ff-only || { warn "Failed to update ${dest_dir}"; return 1; }
  fi
  return 0
}

# build_in_dir <dir> <make-target...>
build_in_dir() {
  local dir="$1"; shift
  if [ ! -d "${dir}" ]; then
    warn "build: ${dir} does not exist"
    return 1
  fi
  ( cd "${dir}" && make "$@" ) || { warn "build failed in ${dir}: make $*"; return 1; }
}

# clone_shallow <repo_url> <dest_dir>
clone_shallow() {
  local repo_url="$1" dest_dir="$2"
  if [ -d "${dest_dir}/.git" ]; then
    git -C "${dest_dir}" pull --ff-only || { warn "Failed to update ${dest_dir}"; return 1; }
    return 0
  fi
  if [ -n "$(ls -A "${dest_dir}" 2>/dev/null)" ]; then
    warn "${dest_dir} exists but is not a git checkout — leaving it alone"
    return 1
  fi
  git clone --depth 1 "${repo_url}" "${dest_dir}" || { warn "Failed to clone ${repo_url}"; return 1; }
}

# install_git_uv_tool <repo_url> <dir> <req_file> <binary_name> <wrapper_dest>
# An empty req_file means the repo has no external requirements (cupp, commix).
install_git_uv_tool() {
  local repo_url="$1" dir="$2" req_file="$3" binary_name="$4" wrapper_dest="$5"
  local extra_pkgs="${6:-}" py
  if declare -F uv_python_for >/dev/null 2>&1; then
    py="$(uv_python_for "$(basename "${dir}")")"
  else
    py="${PYTHON_PIN:-3.12}"
  fi

  clone_or_update "${repo_url}" "${dir}" || return 1
  (
    cd "${dir}" || exit 1
    uv venv --clear --python "${py}" .venv || exit 1
    if [ -n "${req_file}" ]; then
      uv pip install --python .venv/bin/python -r "${req_file}" || exit 1
    fi
    if [ -n "${extra_pkgs}" ]; then
      # shellcheck disable=SC2086  # intentional word splitting of the package list
      uv pip install --python .venv/bin/python ${extra_pkgs} || exit 1
    fi
  ) || { warn "uv install for ${dir} failed"; return 1; }

  if [ ! -x "${dir}/.venv/bin/python" ]; then
    warn "uv install for ${dir} produced no virtualenv"
    return 1
  fi

  sudo tee "${wrapper_dest}" >/dev/null <<EOF || { warn "Failed to write ${wrapper_dest}"; return 1; }
#!/usr/bin/env bash
exec "${dir}/.venv/bin/python" "${dir}/${binary_name}" "\$@"
EOF
  sudo chmod +x "${wrapper_dest}" || return 1
  log "Installed wrapper for ${binary_name} at ${wrapper_dest}"
  return 0
}
