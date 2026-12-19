#!/usr/bin/env bash
# Add the machine you are on as a new host of this flake, then build it.
#
# Run it on the new machine, from a plain NixOS install, in your clone of this repo:
#   ./scripts/add-host.sh
#
# It asks a few questions, creates hosts/<name>/ (hardware.nix from the installer,
# default.nix, home.nix), adds <name> to the `hosts` list in flake.nix, `git add`s
# them, and builds with `nixos-rebuild boot` so the new system is the next boot entry
# and the plain install stays in the boot menu as a fallback.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/add-host.sh [options]

  --name NAME             host name (also the folder in hosts/ and the hostname)
  --gpu LIST              comma separated: intel, amd, nvidia, none
  --state-version VER     e.g. 26.11 (default: the one the installer wrote)
  --hardware-config FILE  default: /etc/nixos/hardware-configuration.nix
  --no-build              create the files, don't build
  -y, --yes               don't ask, use the flags and the detected defaults
  -h, --help
EOF
}

die() { echo "error: $*" >&2; exit 1; }

name="" gpu="" state_version="" hw_config="" build=1 yes=0
while [[ $# -gt 0 ]]; do
  case $1 in
    --name) name=${2:?}; shift 2 ;;
    --gpu) gpu=${2:?}; shift 2 ;;
    --state-version) state_version=${2:?}; shift 2 ;;
    --hardware-config) hw_config=${2:?}; shift 2 ;;
    --no-build) build=0; shift ;;
    -y | --yes) yes=1; shift ;;
    -h | --help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
done

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
flake=$repo/flake.nix
[[ -f $flake ]] || die "can't find $flake"
grep -q '^[[:space:]]*hosts = \[' "$flake" || die "no 'hosts = [' list in flake.nix, is this the refactored repo?"

# ask VAR PROMPT DEFAULT: leaves VAR alone if already set, takes the default with --yes
ask() {
  local var=$1 prompt=$2 default=$3 reply
  [[ -n ${!var} ]] && return
  if ((yes)); then
    printf -v "$var" '%s' "$default"
    return
  fi
  read -rp "$prompt [$default] " reply
  printf -v "$var" '%s' "${reply:-$default}"
}

confirm() {
  ((yes)) && return 0
  local reply
  read -rp "$1 [Y/n] " reply
  [[ ${reply:-y} =~ ^[Yy] ]]
}

# --- who is this for -------------------------------------------------------
username=$(sed -n 's/^[[:space:]]*username = "\(.*\)";.*/\1/p' "$flake" | head -n1)
if [[ $(id -un) != "$username" ]]; then
  echo "warning: you are '$(id -un)' but the flake sets up the user '$username'."
  echo "         That user must exist (the installer's username), or login won't work."
  confirm "Continue anyway?" || exit 1
fi

# --- hardware --------------------------------------------------------------
tmp_hw=""
trap '[[ -n $tmp_hw ]] && rm -f "$tmp_hw"' EXIT
: "${hw_config:=/etc/nixos/hardware-configuration.nix}"
if [[ ! -f $hw_config ]]; then
  command -v nixos-generate-config >/dev/null || die "$hw_config not found, and nixos-generate-config isn't available"
  echo "$hw_config not found, generating it."
  tmp_hw=$(mktemp)
  # shellcheck disable=SC2024 # the temp file is ours, only the generator needs root
  sudo nixos-generate-config --show-hardware-config >"$tmp_hw"
  hw_config=$tmp_hw
fi

# --- name ------------------------------------------------------------------
default_name=$(hostname 2>/dev/null | tr 'A-Z.' 'a-z_' | tr -cd 'a-z0-9_-')
ask name "Name for this machine (hosts/<name>)" "${default_name:-newhost}"
[[ $name =~ ^[a-z0-9][a-z0-9_-]*$ ]] || die "'$name' is not a valid name: use lowercase letters, digits, - and _"
[[ ! -e $repo/hosts/$name ]] || die "hosts/$name already exists. Pick another name, or edit it by hand."
grep -q "\"$name\"" "$flake" && die "\"$name\" is already in flake.nix"

# --- state version ---------------------------------------------------------
if [[ -z $state_version ]]; then
  state_version=$(sed -n 's/.*system\.stateVersion *= *"\([0-9.]*\)".*/\1/p' /etc/nixos/configuration.nix 2>/dev/null | head -n1) || true
  : "${state_version:=$(nixos-version 2>/dev/null | cut -d. -f1,2)}" || true
fi
ask state_version "NixOS release this machine was first installed with (stateVersion)" "${state_version:-26.11}"
[[ $state_version =~ ^[0-9]{2}\.[0-9]{2}$ ]] || die "stateVersion should look like 26.11, not '$state_version'"

# --- gpu -------------------------------------------------------------------
detected=""
for dev in /sys/class/drm/card[0-9]*/device/vendor; do
  [[ -r $dev ]] || continue
  case $(<"$dev") in
    0x8086) v=intel ;;
    0x1002) v=amd ;;
    0x10de) v=nvidia ;;
    *) continue ;;
  esac
  [[ ,$detected, == *,$v,* ]] || detected+=${detected:+,}$v
done
ask gpu "GPU drivers: intel, amd, nvidia (comma separated) or none" "${detected:-none}"
gpu_lines=""
IFS=, read -ra gpus <<<"$gpu"
for g in "${gpus[@]}"; do
  case ${g// /} in
    intel) gpu_lines+=$'  drivers.intel.enable = true;\n' ;;
    amd) gpu_lines+=$'  drivers.amdgpu.enable = true;\n' ;;
    nvidia) gpu_lines+=$'  drivers.nvidia.enable = true;\n' ;;
    none | "") ;;
    *) die "unknown gpu '$g': use intel, amd, nvidia or none" ;;
  esac
done
if [[ $gpu == *nvidia* && $gpu != nvidia ]]; then
  echo "note: with an Nvidia + Intel/AMD hybrid you probably want drivers.nvidia-prime"
  echo "      (needs the PCI bus ids, see modules/nvidia-prime-drivers.nix) instead of drivers.nvidia."
fi

# --- summary ---------------------------------------------------------------
cat <<EOF

About to:
  - create hosts/$name/{hardware.nix,default.nix,home.nix}  (stateVersion $state_version, gpu: ${gpu:-none})
  - add "$name" to the hosts list in flake.nix, and git add both
$( ((build)) && echo "  - build it with nixos-rebuild boot (the first build can take over an hour)" )

EOF
confirm "Go ahead?" || exit 1

# --- write -----------------------------------------------------------------
dir=$repo/hosts/$name
mkdir "$dir"
cp "$hw_config" "$dir/hardware.nix"

cat >"$dir/default.nix" <<EOF
# $name. Only what is specific to this hardware goes here, everything else is in ../common.
# Machine specific fixes (webcam, sleep, ...) get added below as you run into them.
{ ... }:

{
  imports = [
    ../common/config.nix
    ./hardware.nix
  ];

${gpu_lines}
  # The release this machine was first installed with. Don't bump on an existing install.
  system.stateVersion = "$state_version";
}
EOF

cat >"$dir/home.nix" <<EOF
{ ... }:

{
  imports = [ ../common/home.nix ];

  # The release this machine was first installed with. Don't bump on an existing install.
  home.stateVersion = "$state_version";
}
EOF

awk -v n="$name" '
  /^[[:space:]]*hosts = \[/ { inlist = 1 }
  inlist && /^[[:space:]]*\];/ { printf "        \"%s\"\n", n; inlist = 0 }
  { print }
' "$flake" >"$flake.new"
mv "$flake.new" "$flake"
grep -q "^        \"$name\"$" "$flake" || die "couldn't add \"$name\" to flake.nix, add it to the hosts list by hand"

# a flake in a git repo ignores files git doesn't know about
if git -C "$repo" rev-parse --git-dir >/dev/null 2>&1; then
  git -C "$repo" add "hosts/$name" flake.nix
fi
echo "Created hosts/$name and added it to flake.nix."

# --- build -----------------------------------------------------------------
if ((build)); then
  cmd=(sudo env NIX_CONFIG='experimental-features = nix-command flakes' nixos-rebuild boot --flake "path:$repo#$name")
  echo "Running: ${cmd[*]}"
  if ! "${cmd[@]}"; then
    echo "The build failed. Fix the error above, then re-run just the build with:" >&2
    echo "  ${cmd[*]}" >&2
    exit 1
  fi
fi

cat <<EOF

Done. Next:
  1. Reboot into it (the plain install stays in the boot menu as a fallback).
  2. Commit and push, so the other machines and the repo have it:
       git add -A && git commit -m "Add host $name" && git push
  3. Secrets (aws, tailscale) need this machine's key added to secrets/secrets.nix, see README.
EOF
