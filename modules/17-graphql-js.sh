#!/usr/bin/env bash
# modules/17-graphql-js.sh
# Module: GraphQL API Enumeration & JavaScript Analysis
#
# GraphQL endpoints hide a full schema behind a single URL, and modern apps
# ship their real attack surface inside JavaScript bundles. Both are separate
# from classic crawling, so they get their own category.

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
# shellcheck source=managers/golang.sh
source "${SCRIPT_DIR}/managers/golang.sh"

export DEBIAN_FRONTEND=noninteractive

banner "Module 17: GraphQL & JavaScript Recon"

install_graphw00f() {
  local dir="${TOOLS_DIR}/graphw00f"
  _LAST_ARTIFACT_DIR="${dir}"
  # The PyPI package named "graphw00f" is an unclaimed-name placeholder, not
  # this tool. Only the GitHub repository is genuine.
  install_git_uv_tool "https://github.com/dolevf/graphw00f.git" \
    "${dir}" "" "main.py" "${OSINT_BIN}/graphw00f" "requests"
}

install_graphql_cop() {
  local dir="${TOOLS_DIR}/graphql-cop"
  _LAST_ARTIFACT_DIR="${dir}"
  install_git_uv_tool "https://github.com/dolevf/graphql-cop.git" \
    "${dir}" "requirements.txt" "graphql-cop.py" "${OSINT_BIN}/graphql-cop"
}

section "GraphQL Enumeration"

# Identifies which GraphQL server implementation is running.
ensure_artifact graphw00f "${TOOLS_DIR}/graphw00f" install_graphw00f
# Recovers a schema even when introspection is disabled, by fuzzing field names.
ensure_cmd clairvoyance uv_tool_install clairvoyance clairvoyance clairvoyance
# Runs the standard GraphQL security checks (introspection, batching, DoS).
ensure_artifact graphql-cop "${TOOLS_DIR}/graphql-cop" install_graphql_cop

section "JavaScript Analysis"

# Extracts URLs, paths, and secrets from JS bundles using a real parser rather
# than regexes.
ensure_cmd jsluice go_install github.com/BishopFox/jsluice/cmd/jsluice
# Collects JS file URLs from a list of pages, feeding jsluice and LinkFinder.
ensure_cmd subjs go_install github.com/lc/subjs

log "Module 17: GraphQL and JavaScript recon tools complete."
module_finish "Module 17"
