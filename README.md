# Modular CTF & Penetration Testing Tool Installer

A modular, idempotent Bash framework for provisioning a Debian/Ubuntu host with CTF and penetration-testing tooling.

> **Status:** the module layer is implemented and runnable. `install.sh` now provisions the language toolchains it needs, records per-tool install state, and verifies each tool with a real probe. Only `modules/00-bootstrap.sh` remains a deliberate manual step.

## Overview

```text
install.sh
  -> config/        overridable paths, version pins, flags, category map
  -> managers/      Go, Homebrew, uv, Rust, Mamba, and Ruby bootstraps
  -> modules/       one script per tool category
  -> lib/           logging, package wrappers, git/GitHub helpers, state, verify
  -> verify/        expected-binary list and 4-state verification runner
```

`install.sh` resolves the selected categories, installs the toolchains those categories need, runs each module in a child `bash`, then verifies only the selected categories. Each module is also standalone (`bash modules/08-passwords.sh`), so it can be re-run on its own.

Three principles keep the framework honest:

- **Guard every install.** Modules call `ensure_cmd` / `ensure_artifact` / `ensure_dir` / `ensure_file`; those guard on the tool's actual state rather than on a raw `command -v`.
- **Record what happened.** Every attempt writes a record to `.state/<tool>.state`, including failures. A module cannot exit 0 while a tool it tried to install is missing.
- **Verify by running.** `verify/` probes each binary with a small, safe flag instead of trusting `command -v` alone. A tool that exists but crashes is reported `BROKEN`, never `OK`.

## Features

- **Category-based installs** - everything, a subset (`--only`), or everything except selected categories (`--skip`).
- **Idempotent guards** - an installed, working tool is skipped; a `PARTIAL` or `BROKEN` one is retried.
- **Multiple sources** - APT, Homebrew, Go, uv, Cargo, Mamba, RubyGems, GitHub releases, and source builds.
- **uv-only Python** - every Python tool runs in a uv-managed virtualenv on a uv-managed interpreter. No `pip`, `python3 -m venv`, or system-Python wrappers.
- **Toolchains first** - `install.sh` runs the required managers before any module, in a fixed order.
- **4-state ledger** - `ABSENT`, `PARTIAL`, `BROKEN`, and `OK` per tool, readable by operators and automation.
- **Real verification** - probes with a timeout, stdout/stderr discarded, stdin closed.
- **Persistent PATH** - managers append to `/etc/profile.d/ctf-tools.sh`.
- **Credentials from `.env`** - recon API keys are never embedded in tracked files.
- **CI** - `bash -n`, ShellCheck (errors only), and a wiring check on every PR.

## Requirements

- Debian or Ubuntu (tested on Ubuntu 26.04.1 LTS), `x86_64` (several downloads hard-code `amd64`).
- Bash 4+, `git`, `unzip`, `wget`, internet access.
- Disk space for Metasploit, Ghidra, Havoc, SageMath, SecLists, and BloodHound CE.
- A non-root user with working `sudo`.

> Run as a normal sudo-capable user, **not** with `sudo bash install.sh`. Modules call `sudo` internally and use `$USER`/`$HOME`; running as root produces wrong ownership and paths.

## Quick start

The canonical location is `/opt/tools/installer`, but the checkout is movable: `INSTALLER_DIR` is derived from the script, and every other path is overridable from the environment (see `config/defaults.sh`).

```bash
sudo mkdir -p /opt/tools && sudo chown "$USER":"$USER" /opt/tools
git clone https://github.com/mugabiBenjamin/installer.git /opt/tools/installer
cd /opt/tools/installer

# Optional: recon API keys (see Secrets and environment variables).
cp .example.env .env && chmod 600 .env && $EDITOR .env

# 1. Base system — deliberately manual, not run by install.sh.
bash modules/00-bootstrap.sh

# 2. Toolchains, modules, and verification.
#    install.sh runs the managers the selected categories need.
bash install.sh

# 3. Load the persisted PATH for your own shell.
source /etc/profile.d/ctf-tools.sh
```

Focused runs:

```bash
bash install.sh --only web,passwords
bash install.sh --skip windows,wireless,re
bash install.sh --minimal
bash install.sh --only re --no-ghidra --no-pwndbg
bash modules/08-passwords.sh    # standalone module
bash verify/verify.sh --only passwords
```

Scripts are committed without the executable bit (`100644`), so invoke them with `bash` rather than `./install.sh`.

To install outside the default prefix:

```bash
TOOLS_DIR="$HOME/ctf-tools" bash install.sh --only web
```

## Secrets and environment variables

Recon credentials are read from a gitignored repository-root `.env`; commit only `.example.env`. Generated config files are:

- theHarvester: `~/.theHarvester/api-keys.yaml`
- Amass: `~/.config/amass/config.ini`
- Shodan CLI: `~/.config/shodan/api_key` (or `~/.shodan/api_key` if that directory already exists)
- Censys CLI: `~/.config/censys/censys.cfg`

Existing configs are preserved. To regenerate one, move or remove it and rerun `bash modules/03-recon-passive.sh`. Credential values are never logged, and generated files are mode `600`.

## Categories and modules

| Category       | Module(s)                                              | Main tools and components                                                                                                                                                                                                                                                                                                               |
| -------------- | ------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `network`      | `01-network.sh`                                        | nmap, tcpdump, masscan, Wireshark/tshark, rustscan, amass, naabu, smbclient, smbmap, onesixtyone, snmpwalk, redis-cli                                                                                                                                                                                                                   |
| `web`          | `02-web-enum.sh`                                       | whatweb, ffuf, sqlmap, nikto, gobuster, feroxbuster, testssl.sh, subfinder, nuclei, dnsx, katana, httpx, kiterunner (`kr`)                                                                                                                                                                                                              |
| `recon`        | `03-recon-passive.sh`, `03-recon-active.sh`            | shodan, censys, cloud_enum, holehe, crosslinked, theHarvester, SpiderFoot, recon-ng, Sherlock, TruffleHog, h8mail, gitleaks, assetfinder, waybackurls, chaos, dnsrecon, dnsenum, wafw00f, arjun, ParamSpider, git-dumper, LinkFinder, SecretFinder, dalfox, Metabigor, gau, massdns, puredns, gowitness, alterx, asnmap, cdncheck, anew |
| `windows`      | `04-windows-ad.sh`                                     | Impacket, evil-winrm, NetExec (`nxc`), Neo4j, BloodHound CE, bloodhound-python, Kerbrute, enum4linux-ng, ldapdomaindump, pypykatz, Ligolo-ng, Chisel, pwncat-cs                                                                                                                                                                         |
| `postexploit`  | `05-postexploit-linux.sh`, `05-postexploit-windows.sh` | linpeas, LSE, linux-exploit-suggester, pspy, winPEAS, Rubeus, Mimikatz, SharpHound, PowerSploit, Nishang                                                                                                                                                                                                                                |
| `webattacks`   | `06-web-attacks.sh`                                    | dalfox, nomore403, interactsh-client, corscanner, jwt_tool, commix, Ghauri, crlfuzz, tplmap, searchsploit, wpscan                                                                                                                                                                                                                       |
| `netattacks`   | `07-network-attacks.sh`                                | Responder, mitm6, Bettercap, Coercer, PetitPotam                                                                                                                                                                                                                                                                                        |
| `passwords`    | `08-passwords.sh`                                      | hashcat, John the Ripper, Hydra, fcrackzip, pdfcrack, haiti, nth, CeWL, CUPP, username-anarchy                                                                                                                                                                                                                                          |
| `wireless`     | `09-wireless.sh`                                       | aircrack-ng suite, hcxtools, hcxdumptool                                                                                                                                                                                                                                                                                                |
| `c2`           | `10-c2.sh`                                             | Sliver, Havoc (opt-in; excluded from the default run)                                                                                                                                                                                                                                                                                   |
| `re`           | `11-re-forensics.sh`                                   | radare2, binwalk, strace, ltrace, UPX, ghex, checksec, Rizin, Cutter, Ghidra, pwndbg, foremost, scalpel, exiftool, steghide, zbar-tools, FFmpeg, MediaInfo, SoX, TestDisk, Sleuth Kit (`fls`), Autopsy                                                                                                                                  |
| `wordlists`    | `12-wordlists.sh`                                      | SecLists, rockyou.txt, PayloadsAllTheThings, `~/wordlists` symlink                                                                                                                                                                                                                                                                      |
| `config`       | `13-config.sh`                                         | baseline `~/.tmux.conf`, `~/.vimrc`, ZSH alias fixes, profile sourcing, conda init guidance                                                                                                                                                                                                                                             |
| `cargo`        | `14-cargo-tools.sh`                                    | ripgrep, fd-find, bat, hexyl, tokei                                                                                                                                                                                                                                                                                                     |
| `mamba`        | `15-mamba-tools.sh`                                    | SageMath                                                                                                                                                                                                                                                                                                                                |
| `gem`          | `16-gem-tools.sh`                                      | zsteg, one_gadget, evil-winrm                                                                                                                                                                                                                                                                                                           |
| `graphqljs`    | `17-graphql-js.sh`                                     | graphw00f, clairvoyance, graphql-cop, jsluice, subjs                                                                                                                                                                                                                                                                                    |
| `cloudid`      | `18-cloud-identity.sh`                                 | AWS CLI v2 (`aws`; Debian package `awscli`), pacu, enumerate-iam, cloudfox, azure-cli, AzureHound, ROADtools (`roadrecon`, `roadtx`)                                                                                                                                                                                                    |
| `cloudposture` | `19-cloud-posture.sh`                                  | trivy, kube-hunter, kubescape, ScoutSuite (`scout`)                                                                                                                                                                                                                                                                                     |
| `socialeng`    | `20-social-engineering.sh`                             | gophish, evilginx, Social-Engineer Toolkit, swaks (opt-in; phishing infrastructure)                                                                                                                                                                                                                                                     |
| `exploit`      | `21-metasploit.sh`                                     | Metasploit Framework (`msfconsole`, `msfvenom`)                                                                                                                                                                                                                                                                                         |

`modules/00-bootstrap.sh` is a base-system module but is not in `CATEGORY_MAP`; run it manually.

`windows` installs `docker.io` and the `docker-compose-v2` plugin because BloodHound CE runs as a Docker stack. The module does not start the stack: run `bloodhound-cli install` once, then read the generated admin password from `bloodhound-cli logs`.

Two categories are intentionally opt-in and are excluded from `ALL_CATEGORIES` and from the default verification sweep:

- `c2` - `bash install.sh --only c2`
- `socialeng` - `bash install.sh --only socialeng`

## Toolchain managers

Managers bootstrap the language runtimes. `install.sh` invokes the ones required by the selected categories before any module, in a fixed order (Go and uv first, Mamba last so it never shadows Go binaries). Each manager is still standalone: run the script to install, or source it to use its functions.

| Script                 | Installs                                     | Persisted path                      |
| ---------------------- | -------------------------------------------- | ----------------------------------- |
| `managers/golang.sh`   | Go in `/usr/local/go`, `GOPATH=$HOME/go`     | `/usr/local/go/bin`, `$HOME/go/bin` |
| `managers/homebrew.sh` | Homebrew on Linux                            | Homebrew `shellenv`                 |
| `managers/uv.sh`       | uv plus Python `PYTHON_PIN` (default `3.12`) | `$HOME/.local/bin`, uv Python dir   |
| `managers/rust.sh`     | rustup, Cargo                                | `$HOME/.cargo/bin`                  |
| `managers/mamba.sh`    | Miniforge/Mamba                              | `/opt/miniforge3/bin`               |
| `managers/ruby.sh`     | Ruby, RubyGems                               | user gem bin directory              |

Each manager appends to `/etc/profile.d/ctf-tools.sh`; a running shell does not pick that up, so `source` it or open a new login shell. If a manager writes to a system prefix, make that prefix writable by the target user rather than running the whole manager as root.

`uv` and `go` are critical for the categories that need them: if either is still missing after its manager runs, `install.sh` stops with an actionable error. Optional runtimes (Ruby, Homebrew, Mamba) degrade to warnings, and the affected tools are recorded as failed rather than silently skipped.

## CLI reference

```text
bash install.sh [--only <categories>] [--skip <categories>]
                [--minimal] [--no-ghidra] [--no-pwndbg]
```

| Flag                 | Behavior                                                                                                        |
| -------------------- | --------------------------------------------------------------------------------------------------------------- |
| `--only <cat1,cat2>` | Runs only the listed categories. Takes precedence over `--skip`.                                                |
| `--skip <cat1,cat2>` | Runs every default category except the listed ones.                                                             |
| `--minimal`          | Excludes `c2`, `wordlists`, `mamba`, `postexploit`, and `exploit`; also disables Ghidra and pwndbg inside `re`. |
| `--no-ghidra`        | Exports `INSTALL_GHIDRA=false`; module 11 skips Ghidra.                                                         |
| `--no-pwndbg`        | Exports `INSTALL_PWNDBG=false`; module 11 skips pwndbg.                                                         |

Flags are exported, so child module processes see them even though each module re-sources `config/defaults.sh`. Valid categories are the left-hand column of [Categories and modules](#categories-and-modules).

## Install state ledger

Every `ensure_*` call writes `${STATE_DIR}/<tool>.state` (default `.state/` in the repo, gitignored). A record is `KEY=VALUE` lines: `tool`, `status`, `method`, `last_exit`, `timestamp`, `epoch`, `artifact_dir`, `version`, `run_id`, and `note`. Writes are atomic.

Four states describe a tool:

| State     | Meaning                                                                                      |
| --------- | -------------------------------------------------------------------------------------------- |
| `ABSENT`  | No binary, no artifact directory, no record.                                                 |
| `PARTIAL` | An artifact directory or virtualenv exists but the binary is missing, or the attempt failed. |
| `BROKEN`  | The binary exists but its probe exits non-zero, crashes, or times out.                       |
| `OK`      | The binary exists and its probe succeeds, or the tool is explicitly presence-only.           |

Verification reads live state rather than trusting the ledger, so a stale record cannot make a missing tool look installed. Set `STATE_DIR` to relocate the ledger.

Downloaded archives are staged in `${TMP_DIR}` (default `.cache/tmp` in the repo). The default is deliberately not `/tmp`: several modules fetch and unpack multi-gigabyte archives, and `/tmp` is commonly a RAM-backed tmpfs where such a download exhausts memory.

## Verification

```bash
bash verify/verify.sh                    # all default categories
bash verify/verify.sh --only web,recon   # selected categories (alias: --category)
bash verify/verify.sh --list             # print tool/category/probe wiring, exit 0
```

`verify/verify.sh` walks `verify/expected_cmds.sh` (currently **175 expected commands**), filters by category, and probes each tool:

- A probe runs as `timeout 5 <tool> <args> </dev/null`, output discarded. Non-zero means `BROKEN`.
- `CMD_CHECKS[tool]=""` means presence-only: the binary must exist and be executable, but is never invoked. This is used where no safe, fast probe exists (`whatweb`, `responder`, `setoolkit`, and similar).
- A tool missing from `CMD_CHECKS` is probed with `--version`.

`--list` is the CI wiring check: it fails if a tool is missing a category or probe entry that would make verification unreliable.

`install.sh` verifies only the categories it actually ran and exits non-zero when a module failed or a selected tool is unusable. Categories in `OPTIONAL_CATEGORIES` (`c2`, `socialeng`) are skipped unless named explicitly.

The expected list is a target, not a promise: entries such as `tmux`, `jq`, `pandoc`, and `locate` belong to the base system and are installed by `00-bootstrap.sh`, not by a category module.

## Wiring notes

- `modules/00-bootstrap.sh` is not in `CATEGORY_MAP`, so `install.sh` never runs it. Run it manually on a fresh host.
- `install.sh` runs the required managers itself. Sourcing a manager only defines functions; running it installs the toolchain.
- Each module runs in a child `bash`, so PATH and exports do not carry between modules. `install.sh` exports the toolchain PATH to its children, and `lib/env.sh` persists to `/etc/profile.d/ctf-tools.sh` for future shells.
- `--minimal`, `--no-ghidra`, and `--no-pwndbg` are enforced and exported to child modules.
- Paths in `config/defaults.sh` are defaults, not constants: `INSTALLER_DIR`, `TOOLS_DIR`, `OSINT_BIN`, `STATE_DIR`, and the rest are environment-overridable. The canonical `/opt/tools` layout is only a default.
- `config/versions.sh` is sourced by `config/defaults.sh`, so pins and upstream URLs are live and centralised.
- Scripts use `set -uo pipefail` (no `-e`). Optional-tool failures warn and continue; a module aggregates them with `module_finish` and returns non-zero, so exit status is meaningful. Only `uv`, `go`, and `git` are treated as hard stops.
- Python tooling goes through uv only. Every `uv venv` is created with `--python "${PYTHON_PIN}"`, and `managers/uv.sh` runs `uv python install` so the interpreter always resolves. Tools with a newer `requires-python` get a per-tool override from `TOOL_PYTHON_PIN` (theHarvester uses 3.14).
- Privileged package commands run with stdin from `/dev/null`. A child that prompts then fails instead of being stopped with `SIGTTIN`, which previously hung a background installer forever.
- Rapid7's APT repository is not added to the host. Its signed index is intermittently inconsistent (the Release file advertises a size/hash the CDN does not serve), and a broken entry makes every `apt-get update` fail. Module 21 resolves the current `.deb` from the signed `Packages` index, verifies its SHA256, and installs that file.

## Installing on an existing machine

```bash
bash verify/verify.sh || true
cat .state/*.state 2>/dev/null | grep -E '^(tool|status|last_exit)=' | head -40

for c in go brew uv cargo ruby gem mamba; do
  printf '%-6s ' "$c"
  command -v "$c" || echo MISSING
done

source /etc/profile.d/ctf-tools.sh 2>/dev/null || true
type -a go brew uv cargo ruby gem mamba 2>/dev/null
```

Then keep these risks in mind:

- **Toolchains off `PATH` count as missing.** `ensure_cmd` probes the visible command, so add an existing toolchain to `PATH` instead of reinstalling it.
- **The ledger tells you what failed.** A `PARTIAL` or `BROKEN` record means the next run retries that tool; it does not mean the previous run was clean.
- **Do not run the full bootstrap blindly.** It performs `sudo apt upgrade -y` and recursively chowns `/opt/tools`, `/usr/share/wordlists`, `/usr/share/seclists`, and `/usr/share/payloadsallthethings`. Prepare the directories manually and install only the base packages you need if that is unwanted.
- **Directory and symlink conflicts.** `clone_or_update` needs a real `.git` directory, and a non-empty non-git directory can block a clone. `ensure_dir` treats any non-empty directory as installed.
- **Existing configs are preserved.** `~/.tmux.conf`, `~/.vimrc`, and recon tool configs are only created when absent; put new values in `.env`.
- **Idempotency is version-blind.** A working tool is skipped regardless of version. Remove the binary or its artifact directory only if you intend to reinstall it.

## Extending the framework

### Add a module

1. Create `modules/NN-name.sh`:

   ```bash
   #!/usr/bin/env bash
   set -uo pipefail

   SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
   source "${SCRIPT_DIR}/config/defaults.sh"
   source "${SCRIPT_DIR}/lib/log.sh"
   source "${SCRIPT_DIR}/lib/pkg.sh"

   banner "Module NN: Description"

   ensure_cmd example apt_install example

   log "Module NN complete."
   module_finish "Module NN"
   ```

2. Register it in `config/categories.sh`: add the file to `CATEGORY_MAP`, declare its toolchains in `CATEGORY_TOOLCHAINS`, and add the category to `ALL_CATEGORIES` if it should run by default.
3. Add every expected binary to `verify/expected_cmds.sh`: the `EXPECTED_CMDS` list, `CMD_CATEGORY`, and a probe in `CMD_CHECKS` (use `""` for presence-only).
4. Check syntax with `bash -n install.sh config/*.sh lib/*.sh managers/*.sh modules/*.sh verify/*.sh`, then run `bash verify/verify.sh --list` to confirm the wiring.

### Add a tool to an existing module

Prefer the idempotent wrappers over calling package managers directly:

```bash
ensure_cmd <binary> apt_install <package>
ensure_cmd <binary> go_install <module-path>
ensure_cmd <binary> brew_install <formula>
ensure_cmd <binary> cargo_install <crate>
ensure_cmd <binary> uv_tool_install <name> <package> <binary> [link_name]
ensure_cmd <binary> gem_install <gem>
ensure_cmd <binary> mamba_install <package> [channel]

ensure_artifact <binary> <artifact-dir> <installer-function>
ensure_dir <dir> <installer-function>
ensure_file <path> <installer-function>
```

Use `fetch_latest_github_release <owner/repo> <include-regex> [exclude-regex]` for release assets; it returns empty on failure, so guard with `[ -n "$URL" ]`. Do not anchor patterns with `$`: GitHub API JSON lines end with `",` and an anchored pattern never matches. Source `lib/trap.sh` and use `register_tmp` for downloaded archives.

## Troubleshooting

| Symptom                                           | Cause and fix                                                                                                                    |
| ------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `./install.sh: Permission denied`                 | Scripts have no executable bit. Run `bash install.sh`.                                                                           |
| `go`, `uv`, `cargo`, `brew`, or `mamba` not found | Run the matching manager manually, then `source /etc/profile.d/ctf-tools.sh`.                                                    |
| Module exits non-zero after installing tools      | At least one `ensure_*` recorded a failed install. Read the warnings and the matching `.state/<tool>.state` record.              |
| A tool is reported `BROKEN`                       | The binary exists but its probe fails. Run the probe from `verify/verify.sh --list` by hand; reinstall the tool if needed.       |
| `verify.sh` reports many missing binaries         | Expected: verification covers categories you may not have installed. Use `--only <category>`.                                    |
| `--no-ghidra` / `--no-pwndbg` has no effect       | Confirm you are running through `install.sh`, which exports the flags; a direct `bash modules/11-re-forensics.sh` uses defaults. |
| Wireshark cannot capture as a normal user         | Group changes need a logout/login or new session.                                                                                |
| An existing tool is skipped                       | The idempotency guard. Remove the binary or directory only if you intend to reinstall it.                                        |
| `awscli: command not found`                       | `awscli` is the Debian package name; the command it installs is `aws`. Run `aws --version` and `aws configure`.                  |
| `locate: command not found`                       | `plocate` provides it. Run `bash modules/00-bootstrap.sh`, or install `plocate` directly.                                        |
| Metasploit will not install from the Rapid7 repo  | Its signed index is intermittently inconsistent, so `apt-get update` aborts. Module 21 downloads and verifies the .deb directly. |
| Recon API keys are not applied                    | Existing configs are preserved. Edit `.env`, remove the relevant config, and rerun `bash modules/03-recon-passive.sh`.           |
| An installer hangs after a `sudo` prompt          | Privileged commands should not read the terminal. Ensure new code passes `</dev/null`; re-authenticate with `sudo -v`.           |

## Conventions

- Bash only; start scripts with `set -uo pipefail` and resolve paths from `BASH_SOURCE`.
- Use `banner`, `section`, `log`, `warn`, and `err` from `lib/log.sh` instead of raw `echo`. Reserve `err` for critical failures; modules should use `module_finish`.
- Install logic belongs in `lib/pkg.sh` and `managers/`; verification belongs in `lib/verify.sh` / `verify/`; state belongs in `lib/state.sh`. Do not duplicate it in modules.
- Python tooling goes through uv with an explicit `--python "${PYTHON_PIN}"`. Do not call `pip`, `python3 -m venv`, or `exec python3 script.py`.
- Use descriptive branches (`feat/<area>`, `fix/<area>`, `docs/<area>`) and imperative, capitalized commit subjects.
- Keep real credentials in `.env` (gitignored) and commit only `.example.env`. Never log credential values.
- Do not commit `repomix-output.xml`, `install-*.log`, `*.log`, `.env`, `.state/`, or local `AGENTS.local.md` files; they are gitignored.
- Run `bash -n` and `bash verify/verify.sh --list` before committing; CI runs both plus ShellCheck on every PR.

## Security notice

This project installs offensive-security tooling and modifies system packages, PATH configuration, and tool directories. Use it only on systems you own or are explicitly authorised to test. Prefer an isolated VM or lab, and review modules before running them with `sudo`.
