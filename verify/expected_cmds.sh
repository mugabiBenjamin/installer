#!/usr/bin/env bash
# verify/expected_cmds.sh
# Expected binaries, their category, and the probe used to check them.
#
# CMD_CHECKS entries:
#   "some-flag"  -> run `<tool> some-flag`; non-zero/timeout means BROKEN
#   ""           -> presence-only: OK when the binary exists and is executable.
#                   Used where no safe, fast, side-effect-free probe exists.
# A tool missing from CMD_CHECKS is probed with `--version` (see lib/state.sh).

EXPECTED_CMDS=(
  # Bootstrap / utilities
  vim objdump htop gpg tree tmux jq pandoc uv rlwrap socat proxychains4 download-mibs locate

  # Package managers / toolchains
  cargo rustc go mamba

  # Network / scanning
  nmap tcpdump wireshark tshark rustscan naabu masscan amass subfinder smbclient smbmap onesixtyone snmpwalk redis-cli

  # Web enum
  whatweb ffuf feroxbuster httpx nuclei dnsx katana kr sqlmap gobuster nikto testssl.sh

  # Recon passive
  shodan censys cloud_enum theHarvester spiderfoot recon-ng sherlock trufflehog assetfinder waybackurls holehe crosslinked h8mail gitleaks chaos

  # Recon active
  dnsrecon dnsenum wafw00f arjun paramspider linkfinder secretfinder git-dumper dalfox metabigor gau
  massdns puredns gowitness alterx asnmap cdncheck anew

  # Windows / AD
  impacket-secretsdump impacket-psexec impacket-wmiexec evil-winrm nxc kerbrute enum4linux-ng ldapdomaindump pypykatz bloodhound-cli bloodhound-python ligolo-proxy chisel pwncat docker

  # Passwords
  hashcat john hydra fcrackzip pdfcrack haiti nth cewl cupp username-anarchy

  # Wireless
  aircrack-ng airodump-ng hcxpcapngtool hcxdumptool

  # Web attacks
  jwt_tool commix nomore403 interactsh-client corscanner ghauri tplmap searchsploit crlfuzz wpscan

  # Network attacks
  responder mitm6 bettercap coercer petitpotam

  # RE / forensics
  radare2 binwalk rizin ghex strace ltrace upx foremost exiftool steghide zbarimg ffmpeg mediainfo sox
  checksec cutter ghidraRun autopsy scalpel fls

  # Cargo
  rg fd bat hexyl tokei

  # Gem
  zsteg one_gadget

  # GraphQL / JavaScript
  graphw00f clairvoyance graphql-cop jsluice subjs

  # Cloud identity
  aws pacu enumerate-iam cloudfox az azurehound roadrecon roadtx

  # Container / cloud posture
  trivy kube-hunter kubescape scout

  # Social engineering (opt-in via --only socialeng)
  gophish evilginx setoolkit swaks

  # C2 (opt-in via --only c2)
  sliver-server sliver

  # Exploitation
  msfconsole msfvenom

  # Mamba / scientific
  sage jupyter
)

# tool -> category (must match config/categories.sh)
declare -A CMD_CATEGORY=(
  [vim]=bootstrap [objdump]=bootstrap [htop]=bootstrap [gpg]=bootstrap
  [tree]=bootstrap [tmux]=bootstrap [jq]=bootstrap [pandoc]=bootstrap
  [uv]=toolchain [rlwrap]=bootstrap [socat]=bootstrap [proxychains4]=bootstrap
  [download-mibs]=bootstrap [locate]=bootstrap

  [cargo]=toolchain [rustc]=toolchain [go]=toolchain [mamba]=toolchain

  [nmap]=network [tcpdump]=network [wireshark]=network [tshark]=network [rustscan]=network
  [naabu]=network [masscan]=network [amass]=network [smbclient]=network
  [smbmap]=network [onesixtyone]=network [snmpwalk]=network [redis-cli]=network

  [whatweb]=web [ffuf]=web [feroxbuster]=web [httpx]=web [nuclei]=web
  [dnsx]=web [katana]=web [kr]=web [sqlmap]=web [subfinder]=web
  [gobuster]=web [nikto]=web [testssl.sh]=web

  [shodan]=recon [censys]=recon [cloud_enum]=recon [theHarvester]=recon
  [spiderfoot]=recon [recon-ng]=recon [sherlock]=recon [trufflehog]=recon
  [assetfinder]=recon [waybackurls]=recon [holehe]=recon [crosslinked]=recon
  [h8mail]=recon [gitleaks]=recon [chaos]=recon
  [dnsrecon]=recon [dnsenum]=recon [wafw00f]=recon
  [arjun]=recon [paramspider]=recon [linkfinder]=recon [secretfinder]=recon
  [git-dumper]=recon [dalfox]=recon [metabigor]=recon [gau]=recon
  [massdns]=recon [puredns]=recon [gowitness]=recon [alterx]=recon
  [asnmap]=recon [cdncheck]=recon [anew]=recon

  [impacket-secretsdump]=windows [impacket-psexec]=windows
  [impacket-wmiexec]=windows [evil-winrm]=windows [nxc]=windows
  [kerbrute]=windows [enum4linux-ng]=windows [ldapdomaindump]=windows
  [pypykatz]=windows [bloodhound-cli]=windows [bloodhound-python]=windows
  [ligolo-proxy]=windows [chisel]=windows [pwncat]=windows [docker]=windows

  [graphw00f]=graphqljs [clairvoyance]=graphqljs [graphql-cop]=graphqljs
  [jsluice]=graphqljs [subjs]=graphqljs

  [aws]=cloudid [pacu]=cloudid [enumerate-iam]=cloudid [cloudfox]=cloudid
  [az]=cloudid [azurehound]=cloudid [roadrecon]=cloudid [roadtx]=cloudid

  [trivy]=cloudposture [kube-hunter]=cloudposture [kubescape]=cloudposture
  [scout]=cloudposture

  [gophish]=socialeng [evilginx]=socialeng [setoolkit]=socialeng
  [swaks]=socialeng

  [sliver-server]=c2 [sliver]=c2

  [msfconsole]=exploit [msfvenom]=exploit

  [sage]=mamba [jupyter]=mamba

  [hashcat]=passwords [john]=passwords [hydra]=passwords [fcrackzip]=passwords
  [pdfcrack]=passwords [haiti]=passwords [nth]=passwords [cewl]=passwords
  [cupp]=passwords [username-anarchy]=passwords

  [aircrack-ng]=wireless [airodump-ng]=wireless [hcxpcapngtool]=wireless
  [hcxdumptool]=wireless

  [jwt_tool]=webattacks [commix]=webattacks
  [nomore403]=webattacks [interactsh-client]=webattacks [corscanner]=webattacks
  [ghauri]=webattacks [tplmap]=webattacks [searchsploit]=webattacks
  [crlfuzz]=webattacks [wpscan]=webattacks

  [responder]=netattacks [mitm6]=netattacks [bettercap]=netattacks
  [coercer]=netattacks [petitpotam]=netattacks

  [radare2]=re [binwalk]=re [rizin]=re [ghex]=re [strace]=re [ltrace]=re
  [upx]=re [foremost]=re [exiftool]=re [steghide]=re [zbarimg]=re
  [ffmpeg]=re [mediainfo]=re [sox]=re [checksec]=re [cutter]=re [ghidraRun]=re
  [autopsy]=re [scalpel]=re [fls]=re

  [rg]=cargo [fd]=cargo [bat]=cargo [hexyl]=cargo [tokei]=cargo

  [zsteg]=gem [one_gadget]=gem
)

# tool -> probe. "" means presence-only. Keep this conservative: a wrong flag
# reports a healthy tool as BROKEN, which is worse than an honest presence check.
declare -A CMD_CHECKS=(
  [vim]="--version" [objdump]="--version" [htop]="--version" [gpg]="--version"
  [tree]="--version" [tmux]="-V" [jq]="--version" [pandoc]="--version"
  [uv]="--version" [rlwrap]="--version" [socat]="-V"
  [proxychains4]="" [download-mibs]=""
  [locate]="--version"

  [cargo]="--version" [rustc]="--version" [go]="version"
  [mamba]="--version"

  [nmap]="--version" [tcpdump]="--version" [wireshark]="" [tshark]="--version"
  [rustscan]="--version" [naabu]="-version" [masscan]=""
  [amass]="" [smbclient]="--version" [smbmap]="" [onesixtyone]=""
  [snmpwalk]="--version" [redis-cli]="--version"

  [whatweb]="" [ffuf]="-V" [feroxbuster]="--version"
  [httpx]="-version" [nuclei]="-version" [dnsx]="-version"
  [katana]="-version" [kr]="" [sqlmap]="--version" [subfinder]="-version"
  [gobuster]="--version" [nikto]="-Version" [testssl.sh]="--version"

  [shodan]="--help" [censys]="--version" [cloud_enum]=""
  [theHarvester]="" [spiderfoot]="" [recon-ng]="" [sherlock]="--version"
  [h8mail]="" [gitleaks]="version" [chaos]=""
  [trufflehog]="--version" [assetfinder]="" [waybackurls]="" [holehe]=""
  [crosslinked]=""

  [dnsrecon]="" [dnsenum]="" [wafw00f]="--version" [arjun]=""
  [paramspider]="" [linkfinder]="" [secretfinder]="" [git-dumper]=""
  [dalfox]="version" [metabigor]="" [gau]="--version"
  [massdns]="" [puredns]="" [gowitness]="version" [alterx]="-version"
  [asnmap]="-version" [cdncheck]="-version" [anew]=""

  [impacket-secretsdump]="-h" [impacket-psexec]="-h" [impacket-wmiexec]="-h"
  [evil-winrm]="--version" [nxc]="" [kerbrute]="version"
  [enum4linux-ng]="-h" [ldapdomaindump]="" [pypykatz]=""
  [bloodhound-cli]="" [bloodhound-python]="" [ligolo-proxy]=""
  [chisel]="--version" [pwncat]="--version" [docker]="--version"

  [hashcat]="--version" [john]="" [hydra]="" [fcrackzip]="" [pdfcrack]=""
  [haiti]="" [nth]="" [cewl]="" [cupp]="" [username-anarchy]=""

  [aircrack-ng]="" [airodump-ng]="" [hcxpcapngtool]="" [hcxdumptool]=""

  [jwt_tool]="" [commix]="" [nomore403]=""
  [interactsh-client]="-version" [corscanner]="" [ghauri]=""
  [tplmap]="" [searchsploit]="" [crlfuzz]="-h" [wpscan]="--version"

  [responder]="" [mitm6]="" [bettercap]="" [coercer]="" [petitpotam]="-h"

  [radare2]="-v" [binwalk]="-h" [rizin]="-v" [ghex]="" [strace]="--version"
  [ltrace]="-V" [upx]="--version" [foremost]="-V" [exiftool]="-ver"
  [steghide]="" [zbarimg]="" [ffmpeg]="-version" [mediainfo]="--version"
  [sox]="--version" [checksec]="--version" [cutter]="" [ghidraRun]=""
  # autopsy and scalpel exit 1 on every flag; verify by presence.
  [autopsy]="" [scalpel]="" [fls]="-V"

  [rg]="--version" [fd]="--version" [bat]="--version" [hexyl]="--version"
  [tokei]="--version"

  [zsteg]="" [one_gadget]=""

  [graphw00f]="-h" [clairvoyance]="--help" [graphql-cop]="-h"
  [jsluice]="--help" [subjs]=""

  [aws]="--version" [pacu]="--help" [enumerate-iam]=""
  [cloudfox]="--version" [az]="version" [azurehound]="version"
  [roadrecon]="--help" [roadtx]="--help"

  [trivy]="--version" [kube-hunter]="--help" [kubescape]="version"
  [scout]="--help"

  # evilginx and setoolkit install root-only wrappers that exit 1 for a normal
  # user, so they stay presence-only. gophish answers --version without a
  # server context; the sliver binaries expose a `version` subcommand and have
  # no --version flag.
  [gophish]="--version" [evilginx]="" [setoolkit]="" [swaks]="--version"

  [sliver-server]="version" [sliver]="version"

  # Both launch the embedded Ruby framework, which takes longer than the probe
  # timeout and prompts on first run; verify by presence.
  [msfconsole]="" [msfvenom]=""

  [sage]="--version" [jupyter]="--version"
)
