#!/usr/bin/env bash
# config/categories.sh
# Category short-names mapping & default run lists

declare -A CATEGORY_MAP=(
  ["network"]="01-network.sh"
  ["web"]="02-web-enum.sh"
  ["recon"]="03-recon-passive.sh 03-recon-active.sh"
  ["windows"]="04-windows-ad.sh"
  ["postexploit"]="05-postexploit-linux.sh 05-postexploit-windows.sh"
  ["webattacks"]="06-web-attacks.sh"
  ["netattacks"]="07-network-attacks.sh"
  ["passwords"]="08-passwords.sh"
  ["wireless"]="09-wireless.sh"
  ["c2"]="10-c2.sh"
  ["re"]="11-re-forensics.sh"
  ["wordlists"]="12-wordlists.sh"
  ["config"]="13-config.sh"
  ["cargo"]="14-cargo-tools.sh"
  ["mamba"]="15-mamba-tools.sh"
  ["gem"]="16-gem-tools.sh"
  ["graphqljs"]="17-graphql-js.sh"
  ["cloudid"]="18-cloud-identity.sh"
  ["cloudposture"]="19-cloud-posture.sh"
  ["socialeng"]="20-social-engineering.sh"
  ["exploit"]="21-metasploit.sh"
)

# Toolchains a category needs. install.sh runs the matching managers once,
# before any module, so modules never install a language runtime themselves.
declare -A CATEGORY_TOOLCHAINS=(
  ["network"]="golang"
  ["web"]="golang"
  ["recon"]="golang uv"
  ["windows"]="golang uv ruby"
  ["postexploit"]=""
  ["webattacks"]="golang uv"
  ["netattacks"]="uv"
  ["passwords"]="uv ruby"
  ["wireless"]=""
  ["c2"]="golang"
  ["re"]="uv"
  ["wordlists"]=""
  ["config"]=""
  ["cargo"]="rust"
  ["mamba"]="mamba"
  ["gem"]="ruby"
  ["graphqljs"]="golang uv"
  ["cloudid"]="golang uv"
  ["cloudposture"]="golang uv"
  ["socialeng"]="uv"
  ["exploit"]=""
)

# Categories installed when no --only/--skip is given. C2 is deliberately
# excluded; it requires an explicit `--only c2`.
ALL_CATEGORIES=(
  "network"
  "web"
  "recon"
  "windows"
  "postexploit"
  "webattacks"
  "netattacks"
  "passwords"
  "wireless"
  "re"
  "wordlists"
  "config"
  "cargo"
  "mamba"
  "gem"
  "graphqljs"
  "cloudid"
  "cloudposture"
  "exploit"
)

# Categories excluded from --minimal runs: heavy downloads, compilers, or
# large artifacts with no small-scale CTF value.
MINIMAL_EXCLUDED=(
  "c2"
  "wordlists"
  "mamba"
  "postexploit"
  "exploit"
)

# Categories verification sweeps unless explicitly requested. Mirrors the
# ALL_CATEGORIES exclusion and is re-used by verify/.
OPTIONAL_CATEGORIES=(
  "c2"
  "socialeng"
)
