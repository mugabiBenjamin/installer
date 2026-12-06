# AGENTS.md

Bash-only installer for Debian/Ubuntu CTF and pentest tooling. No package manifest and no local test suite. CI (`.github/workflows/verify.yml`) runs `bash -n`, ShellCheck (errors only), and a wiring check. "Verification" means 4-state probes against `verify/expected_cmds.sh` (currently 175 expected commands).

`AGENTS.md` is the committed, machine-facing counterpart to `README.md`. Keep it portable and review it when installer conventions change.

## Commands

- Syntax check (the only fast local check): `bash -n install.sh config/*.sh lib/*.sh managers/*.sh modules/*.sh verify/*.sh`
- Lint: `mapfile -t f < <(git ls-files '*.sh'); shellcheck --severity=error -x "${f[@]}"`
- Wiring check: `bash verify/verify.sh --list` (one line per tool: name, category, probe).
- Full run: `bash install.sh` as a normal sudo-capable user. Do not use `sudo bash install.sh`: modules call `sudo` internally and use `$USER`/`$HOME`, which become root under sudo.
- Focused runs:
  - `bash install.sh --only web,passwords`
  - `bash install.sh --skip windows,wireless`
  - `bash install.sh --minimal`
  - `bash modules/08-passwords.sh` — modules and managers are standalone
- Verify installed tools: `bash verify/verify.sh [--only <categories>] [--list]`. `--category` is an alias for `--only`. It exits 1 when any selected tool is `ABSENT`, `PARTIAL`, or `BROKEN`.
- `install.sh` runs the managers required by the selected categories, then modules, then `verify/verify.sh --only <selected>`. It exits non-zero when a module failed or a selected tool is unusable.

Scripts are committed without the executable bit (`100644`), so invoke them with `bash`, not `./`.

## Architecture rules

- Install logic lives only in `lib/pkg.sh` and `managers/`. Verification lives only in `lib/verify.sh` and `verify/`. State lives only in `lib/state.sh`.
- Modules call `ensure_cmd` / `ensure_artifact` / `ensure_dir` / `ensure_file`. Do not add a module-level `command -v` guard outside those helpers.
- Every install attempt writes `${STATE_DIR}/<tool>.state`. Status is `ABSENT`, `PARTIAL`, `BROKEN`, or `OK`; verification reads live state, never the ledger alone.
- Wrappers return non-zero on real failure. Modules must end with `module_finish "<label>"` so a module cannot exit 0 after a broken install. Only `uv`, `go`, and `git` are hard stops (`err`).
- Python tooling goes through uv only: no `pip`, no `python3 -m venv`, no `exec python3 script.py`. Every `uv venv` must pass `--python "${PYTHON_PIN}"`.
- All paths, URLs, and version pins belong in `config/defaults.sh` / `config/versions.sh` (environment-overridable), not in modules.

## Wiring gotchas

- `modules/00-bootstrap.sh` is not in `CATEGORY_MAP`; `install.sh` never runs it. Run it manually first on a fresh host.
- `install.sh` runs managers for `CATEGORY_TOOLCHAINS` before any module, in the fixed order `golang uv rust ruby homebrew mamba`. Sourcing `managers/*.sh` only defines functions; running the script installs the toolchain.
- Each module runs in a child `bash`, so PATH and exports do not carry between modules. `install.sh` exports the toolchain PATH to children. `lib/env.sh` persists to `/etc/profile.d/ctf-tools.sh` for future shells.
- `--no-ghidra`, `--no-pwndbg`, and `--minimal` are exported by `install.sh`, so child modules see the same values. Do not go back to non-exported assignments.
- `--minimal` excludes `c2`, `wordlists`, `mamba`, `postexploit`, and `exploit`, and disables Ghidra/pwndbg inside `re`. It does not exclude `re`, `windows`, or the cloud/GraphQL categories.
- `config/defaults.sh` derives `INSTALLER_DIR` from `BASH_SOURCE`; every path is overridable (`TOOLS_DIR`, `OSINT_BIN`, `STATE_DIR`, `TMP_DIR`, ...). Canonical `/opt/tools` values are defaults, not personal paths.
- `config/versions.sh` is sourced by `config/defaults.sh`; its pins and URLs are live. Do not duplicate them inline.
- Scripts use `set -uo pipefail` (no `-e`). Optional-tool failures warn and continue; `module_finish` aggregates them. Exit status alone cannot prove success — inspect warnings and `.state/`.
- `--only c2` is required for module 10; C2 is intentionally absent from `ALL_CATEGORIES`. `socialeng` is also opt-in and listed in `OPTIONAL_CATEGORIES`; default verification skips both.
- Package installs and downloads stage through `${TMP_DIR}` (default `.cache/tmp`, created by `config/defaults.sh`). Do not fall back to `/tmp`: it is often a RAM-backed tmpfs and a multi-gigabyte archive will fill it and fail. `download_and_extract_tarxz_all` exists for `.tar.xz` archives with several top-level directories (`bin/`, `lib/`, `share/`); `..._to` moves only the first directory and silently installs a broken tree.
- `ensure_dir` retries when the directory's ledger record is `PARTIAL` or `BROKEN`, so a failed setup (for example pwndbg) is not treated as installed just because the clone left files behind.
- Privileged package commands must run with stdin from `/dev/null` (`apt-get`, `gem`, vendor scripts). Otherwise a child that prompts is stopped with `SIGTTIN` in a background process group and the installer hangs forever.
- `lib/github.sh` sources `lib/trap.sh`, and `lib/trap.sh` preserves `CLEANUP_FILES` when sourced again. `download_binary` downloads to a user-writable temp file and installs with `sudo install -Dm755`.
- `_find_archive_member` requires `-type f`: archives such as `cloudfox-linux-amd64.zip` contain a top-level directory with the same name as the binary inside it, and a plain `find -name` returns the directory first.
- `fetch_latest_github_release` patterns must not end in `$`: GitHub API JSON lines end with `",`, so an anchored pattern never matches.
- `uv_tool_install <name> <pkg> <binary> [link_name]` checks the final link name for idempotency. `uv_python_for <tool>` applies `TOOL_PYTHON_PIN` overrides.
- `install_git_uv_tool` takes six arguments: repo, dir, requirements file, entry script/command, link path, and optional extra package. It skips `uv pip install -r` when the requirements path is empty.
- `gem_install` installs `libreadline-dev` and `libedit-dev` when neither readline header exists, so native gems such as `evil-winrm` can compile.
- `lib/env.sh` provides `load_env <path>`, which parses `KEY=VALUE` lines without sourcing the file. Module 03 loads the repo-root `.env` for recon credentials, never logs values, and treats a missing `.env` as normal.

## Verification set

- `verify/expected_cmds.sh` currently contains 175 commands across `EXPECTED_CMDS`, `CMD_CATEGORY`, and `CMD_CHECKS`.
- Probe semantics: a string runs `timeout 5 <tool> <args> </dev/null`; `""` means presence-only (never invoke the binary); a missing `CMD_CHECKS` key defaults to `--version`.
- Prefer presence-only over a wrong flag. A wrong flag reports a healthy tool as `BROKEN`, which is worse than an honest presence check.
- `cloud_enum` and `bloodhound-cli` are expected; they are installed by modules 03 and 04.
- `hcxpcapngtool` is the actual command provided by the `hcxtools` package. There is no `hcxtools` binary.
- `--list` is the CI wiring check. It must print a category and a probe for every expected tool.
- Partial runs verify only selected categories; the full default sweep skips `OPTIONAL_CATEGORIES`.

## Conventions for changes

- New module: add `modules/NN-name.sh`, register it in `CATEGORY_MAP` and `CATEGORY_TOOLCHAINS`, add it to `ALL_CATEGORIES` unless it is opt-in, and add its binaries to all three `verify/expected_cmds.sh` structures.
- Module filenames use `NN-name.sh`; the two `03-*` files are intentionally separate passive and active recon modules.
- In modules, prefer `ensure_cmd <cmd> <installer> ...` with `apt_install`, `go_install`, `brew_install`, `cargo_install`, `uv_tool_install`, `gem_install`, or `mamba_install`. Use `ensure_artifact` for a repo/venv directory with no PATH binary, `ensure_dir` for wordlists/databases, and `ensure_file` for single downloaded files.
- End every module with `module_finish "<label>"`.
- Use `banner`/`section`/`log`/`warn`/`err` from `lib/log.sh` (`err` exits 1). Register temporary files with `register_tmp` from `lib/trap.sh` so cleanup runs.
- `fetch_latest_github_release <owner/repo> <include-regex> [exclude-regex]` returns empty on failure; always guard with `[ -n "$URL" ]`.
- Keep real credentials in `.env` (gitignored); commit only `.example.env` with empty placeholders. Never echo or log credential values.
- Git history uses imperative, capitalized subjects (e.g. "Add installation logic for ..."), `feat/<area>` branches, and PR merges.
- Do not commit `repomix-output.xml`, `install-*.log`, `*.log`, `.env`, `.state/`, or local `AGENTS.local.md` files; they are gitignored.
- Keep per-directory agent instructions in nested `AGENTS.md` files when they apply to a subtree (`lib/AGENTS.md`, `modules/AGENTS.md`). Use `AGENTS.local.md` for machine-specific overrides.

## Module-specific notes

- `cloud_enum` and `paramspider` are not published on PyPI. Install them from their Git repositories with `uv_tool_install`.
- `haiti` is the `haiti-hash` Ruby gem, not a Python package.
- Impacket upstream installs scripts as `psexec.py`, `wmiexec.py`, etc. The module creates `impacket-*` symlinks for those entry points, including `impacket-psexec`.
- `pwncat-cs` still imports `pkg_resources`; the module installs `setuptools<81`, writes a small import shim, and wraps it as `pwncat` on Python 3.12. `_uv_tool_repair` detects this class of failure and retries with `setuptools<81`.
- BloodHound CE is installed as `bloodhound-cli` and runs as a Docker stack. Do not re-add a standalone `bloodhound` binary download; BloodHound CE releases have no binary assets. Do not install host Neo4j for CE unless a separate legacy setup needs it.
- Rubeus has no compiled GhostPack release asset. The fallback downloads the community-maintained SharpCollection build.
- Rizin packages are not available in the target Ubuntu release; install the static x86_64 release archive under `${TOOLS_DIR}/rizin`.
- Recon credentials are read from `.env`; module 03 writes theHarvester, Amass, Shodan, and Censys config files only when absent and preserves existing files.
- `hcxtools` provides `hcxpcapngtool`, `hcxhashtool`, and related binaries, not a single `hcxtools` command.
- `massdns` is not packaged for the target Ubuntu release; the module builds it from source. `exploitdb` is unavailable, so `searchsploit` has a fallback path in module 06.
- `byp4xx` was replaced with `nomore403` (upstream stopped compiling), and `x8` was dropped (a pinned `time` crate no longer builds on current Rust). Do not reintroduce either.
- `graphw00f` on PyPI is an unclaimed-name placeholder. Install it from `dolevf/graphw00f`; `graphql-cop` comes from its GitHub repo.
- `cloudfox` is not on the Go module proxy and installs from its release zip. `kubescape` cannot be built with `go install` because its `go.mod` carries `replace` directives; use the release binary.
- `trivy` is not on the Go module proxy; install the `Linux-64bit.tar.gz` release asset.
- `azure-cli` (`az`) comes from Microsoft's installer script (`AZURE_CLI_INSTALL_URL`); there is no Ubuntu package. `gcloud` and `kubectl` have no Ubuntu package either and are documented as manual installs rather than faked.
- `enumerate-iam` ships no requirements file and imports `boto3` directly; pass `boto3` as the extra package to `install_git_uv_tool`.
- `gophish` and `evilginx` release zips store mode `0644`; set the exec bit explicitly and chown the tree to the operator. Their binaries resolve `static/`, `phishlets/`, and `redirectors/` relative to the working directory, so wrappers `cd` into the install directory.
- The Social-Engineer Toolkit must start inside its checkout (it reads `src/core/config.baseline` relative to cwd) and refuses to run as non-root, so its wrapper checks and `cd`s.
- `scout` is the ScoutSuite entry point; the package is `scoutsuite`. `setoolkit` and `evilginx` are presence-only in verification because their wrappers require root and exit 1 otherwise; `gophish` answers `--version`.
- The sliver server and client expose a `version` subcommand and no `--version` flag, so both use `version` as their probe. Module 10 installs both; the client is `sliver`.
- `pwndbg` is installed with `uv venv` + `uv sync` in the interpreter GDB embeds, not upstream `setup.sh`: that script calls `python3 -m venv` and `pip`, which fails without `ensurepip` and violates the uv-only rule. Its `.venv` is created with the GDB-reported Python and `TOOL_PYTHON_PIN[pwndbg]` is the fallback.
- Impacket is guarded on `impacket-psexec`. Debian's `python3-impacket` provides `secretsdump` and `wmiexec` wrappers but ships `psexec` only as an example script, so guarding on `secretsdump` skips the upstream install and leaves psexec missing.
- Module 04 installs `docker.io` plus the `docker-compose-v2` plugin (a file under `/usr/libexec/docker/cli-plugins/`, hence `ensure_file`) but does not start the BloodHound CE stack.
- `nxc`, `masscan`, `autopsy`, `scalpel` and `responder` exit non-zero on every help/version flag while still printing usage, so they are presence-only in verification.
- `theHarvester` needs Python `>=3.14` while `PYTHON_PIN` is `3.12`; keep its `TOOL_PYTHON_PIN` override.
- Ubuntu's `sqlmap` package ships a `#!/usr/bin/env python` shebang but only depends on `python3`, so it exits 127 where no `python` symlink exists. Module 02 installs `python-is-python3` beside it and guards on `install_sqlmap`, not a bare `apt_install sqlmap`.
- `locate` is provided by the `plocate` package: `/usr/bin/locate` and `/usr/bin/updatedb` are `update-alternatives` symlinks created by its postinst, which also builds the initial index. Bootstrap installs it with `ensure_cmd locate apt_install plocate`, not the flat package array, so the ledger records it and a rerun is a no-op.
- Metasploit (module 21, `exploit` category) is installed from the `.deb` named by Rapid7's signed `Packages` index, with its SHA256 checked before `apt-get` touches the file. Do not add Rapid7's APT repository: its index is intermittently inconsistent (the signed `Release` advertises a size/hash the CDN does not serve), which makes every `apt-get update` on the host fail. `msfconsole` and `msfvenom` are presence-only because they start the embedded Ruby framework, exceed the probe timeout, and prompt on first run.

## Repository hygiene and safety

This repo installs offensive-security tooling and may be shared publicly. `AGENTS.md` should contain instructions, not credentials; treat any secret in it as a bug. Before committing `AGENTS.md` or any other file, check for:

- Personal absolute paths (home-directory paths, personal tool directories).
- Internal hostnames, IP addresses, VPN names, jump-box names, or private mirrors.
- Tokens, API keys, passwords, license keys, or C2 callback URLs, even in examples.
- Personal notes, client names, or TODOs naming real people or engagements.
- Private wrappers, payloads, or tool lists that are not already public.
- Real `install-*.log` contents. Logs are machine-specific and must stay gitignored.
- Real `.env` contents. `.env` is local-only; `.example.env` is the tracked template. Do not put real keys in docs, examples, or generated config templates.

The canonical `/opt/tools/...` paths are intentional project defaults; keep them only in `config/defaults.sh` and change them there. Use `AGENTS.local.md` for machine-specific overrides and keep it gitignored.

A quick starting scan (review every match; this is not a substitute for judgment):

```bash
grep -RInE '(/home/|/Users/|api[_-]?key|secret|token|BEGIN .*PRIVATE KEY)' \
  --exclude-dir=.git --exclude='.env' --exclude='.env.*' \
  --exclude='*.log' --exclude='repomix-output.xml' --exclude-dir=.state .
```

If a secret is committed, remove it, rotate it, and rewrite history if necessary. Deleting it in a later commit is not enough.
