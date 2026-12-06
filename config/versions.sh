#!/usr/bin/env bash
# config/versions.sh
# Pinned interpreter/toolchain versions and upstream URLs.
#
# Sourced by config/defaults.sh, so every consumer gets these values. All are
# overridable from the environment; nothing here should be duplicated inline
# in a module.

# Python interpreter provisioned by uv (managers/uv.sh runs `uv python install`).
PYTHON_PIN="${PYTHON_PIN:-3.12}"

# Per-tool interpreter overrides. Tools that declare a newer requires-python
# than PYTHON_PIN get their own uv-managed interpreter; everything else uses
# PYTHON_PIN. Keyed by the tool name passed to uv_tool_install/uv_venv_create.
declare -A TOOL_PYTHON_PIN=(
  [theHarvester]="${THEHARVESTER_PYTHON_PIN:-3.14}"
  [pwndbg]="${PWNDBG_PYTHON_PIN:-3.14}"
)

MIN_GO_VERSION="${MIN_GO_VERSION:-1.21.0}"
MIN_PYTHON_VERSION="${MIN_PYTHON_VERSION:-3.10.0}"

# Upstream endpoints, centralised so mirrors can be substituted.
GITHUB_API_URL="${GITHUB_API_URL:-https://api.github.com}"
GO_VERSION_URL="${GO_VERSION_URL:-https://go.dev/VERSION?m=text}"
GO_DOWNLOAD_URL_TEMPLATE="${GO_DOWNLOAD_URL_TEMPLATE:-https://go.dev/dl/%s.linux-amd64.tar.gz}"
UV_INSTALL_URL="${UV_INSTALL_URL:-https://astral.sh/uv/install.sh}"
RUSTUP_INSTALL_URL="${RUSTUP_INSTALL_URL:-https://sh.rustup.rs}"
BREW_INSTALL_URL="${BREW_INSTALL_URL:-https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh}"
SLIVER_INSTALL_URL="${SLIVER_INSTALL_URL:-https://raw.githubusercontent.com/BishopFox/sliver/master/scripts/install.sh}"
AZURE_CLI_INSTALL_URL="${AZURE_CLI_INSTALL_URL:-https://aka.ms/InstallAzureCLIDeb}"
# Rapid7's APT repository. The .deb is resolved from the signed Packages index
# rather than by adding the repo: the published index is currently inconsistent
# (signed Release advertises a size/hash the CDN does not serve), which makes
# `apt-get update` fail for the whole host.
MSF_APT_BASE="${MSF_APT_BASE:-https://downloads.metasploit.com/data/releases/metasploit-framework/apt}"
ROCKYOU_TXT_URL="${ROCKYOU_TXT_URL:-https://github.com/brannondorsey/naive-hashcat/releases/download/data/rockyou.txt}"
