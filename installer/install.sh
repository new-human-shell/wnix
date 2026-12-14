#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'HELP'
Usage: sudo wnix-install [--root /mnt] [--esp /boot] [--bios-disk /dev/DISK]
                         [--user NAME] [--repo URL --repo-path PATH] [--prepare]

Mount the target filesystems first. On UEFI, mount the EFI system partition
under the target at /boot (or use --esp /boot/efi, for example). On BIOS,
choose the whole disk where GRUB should be installed.

Ark generates an editable starter configuration in the target's /etc/nixos.
Pass --prepare to generate it and exit, then run wnix-install again to install.
The optional GitHub repository is cloned to PATH inside the installed system.
HELP
}

die() {
  printf 'Ark: %s\n' "$*" >&2
  exit 1
}

target=/mnt
esp=/boot
bios_disk=
user=
repo=
repo_path=
prepare=false
while (( $# )); do
  case "$1" in
    --root|--esp|--bios-disk|--user|--repo|--repo-path)
      (( $# >= 2 )) && [[ -n "$2" ]] || die "$1 requires an argument."
      case "$1" in
        --root) target=$2 ;;
        --esp) esp=$2 ;;
        --bios-disk) bios_disk=$2 ;;
        --user) user=$2 ;;
        --repo) repo=$2 ;;
        --repo-path) repo_path=$2 ;;
      esac
      shift 2
      ;;
    --prepare) prepare=true; shift ;;
    --help|-h) usage; exit 0 ;;
    *) die "Unknown option $1. See wnix-install --help." ;;
  esac
done

(( EUID == 0 )) || die 'Run with sudo.'
if ! $prepare && [[ ! -t 0 ]]; then
  die 'Run from a terminal to review the configuration and set a password.'
fi

target=$(realpath -e -- "$target") || die 'Mount the target filesystem first.'
if [[ ! -d "$target" || "$target" -ef / ]] || ! mountpoint -q -- "$target"; then
  die "Mount the target filesystem at $target or specify --root."
fi

exec 9>/run/lock/wnix-install.lock
flock -n 9 || die 'Another Ark session is open.'

config="$target/etc/nixos"
[[ ! -e "$target/etc/NIXOS" ]] || die "There is already a NixOS installation at $target."
[[ "$(realpath -m -- "$config")" == "$config" ]] || die "Use a configuration directory without symlinks."

if [[ -d /sys/firmware/efi ]]; then
  [[ -z "$bios_disk" ]] || die 'This session booted in UEFI mode. Use --esp if needed.'
  [[ "$esp" =~ ^/[a-zA-Z0-9._/-]+$ && "$esp" != / && "$(realpath -m -- "$target$esp")" == "$target$esp" ]] ||
    die 'The EFI mount must be an absolute path inside the target.'
  [[ "$(findmnt -n -o FSTYPE -M "$target$esp")" == vfat ]] ||
    die "Mount the FAT EFI system partition at $target$esp first."
  boot_import="(import ./ark/efi-boot.nix { esp = \"$esp\"; })"
  boot_setting=
else
  if [[ -z "$bios_disk" && -t 0 ]]; then
    lsblk -d -o PATH,SIZE,MODEL,TYPE
    read -r -p 'BIOS boot disk (whole disk, for example /dev/vda): ' bios_disk
  fi
  [[ "$bios_disk" =~ ^/dev/[a-zA-Z0-9._:+/-]+$ && -b "$bios_disk" &&
    "$(lsblk -dn -o TYPE -- "$bios_disk")" == disk ]] || die 'Specify a whole disk with --bios-disk.'
  boot_import=
  boot_setting="boot.loader.grub = { enable = true; device = \"$bios_disk\"; };"
fi

if [[ -z "$user" && -t 0 ]]; then
  default_user=${SUDO_USER:-user}
  [[ "$default_user" != root ]] || default_user=user
  read -r -p "New system login [$default_user]: " user
  user=${user:-$default_user}
fi
user=${user:-user}
[[ "$user" =~ ^[a-z_][a-z0-9_-]*$ && "$user" != root ]] || die 'Choose a normal Linux login name.'

if ! $prepare && [[ -z "$repo" && -z "$repo_path" ]]; then
  read -r -p 'GitHub Nix configuration URL (Enter to skip): ' repo
  if [[ -n "$repo" ]]; then
    read -r -p "Clone to path inside wnix [/home/$user/nix]: " repo_path
    repo_path=${repo_path:-/home/$user/nix}
  fi
fi

python3 "$WNIX_SUPPORT" check "$target" -- "$repo" "$repo_path"
if [[ ! -f "$config/configuration.nix" ]]; then
  mkdir -p -- "$config"
  python3 "$WNIX_SUPPORT" source "$target"
  nixos-generate-config --root "$target" --show-hardware-config > "$config/hardware-configuration.nix"
  cat > "$config/configuration.nix" <<CONFIG
{ ... }:
{
  imports = [
    ./hardware-configuration.nix
    ./ark/ark-system.nix
    $boot_import
  ];
  $boot_setting

  networking.hostName = "wnix";
  networking.networkmanager.enable = true;
  users.users."$user" = {
    isNormalUser = true;
    extraGroups = [ "networkmanager" "wheel" ];
  };

  system.stateVersion = "$WNIX_NIXOS_RELEASE";
}
CONFIG
elif [[ ! -f "$config/ark/ark-system.nix" ]]; then
  die "An existing configuration at $config belongs to another installation."
fi

if $prepare; then
  printf 'Configuration saved at %s. Run wnix-install again to install.\n' "$config"
  exit 0
fi

"${VISUAL:-${EDITOR:-nano}}" "$config/configuration.nix"
read -r -p "Install wnix onto the filesystems mounted at $target? Type install to continue: " answer
if [[ "$answer" != install ]]; then
  printf 'Configuration saved at %s.\n' "$config"
  exit 0
fi

python3 "$WNIX_SUPPORT" preflight "$target" -- "$repo" "$repo_path"
chmod 0755 -- "$target"
export NIXOS_CONFIG="$config/configuration.nix"
cd /
nixos-install --root "$target" --file "$WNIX_NIXPKGS/nixos/default.nix" \
  -I "nixpkgs=$WNIX_NIXPKGS" --no-root-passwd --no-channel-copy
nixos-enter --root "$target" -- /run/current-system/sw/bin/passwd "$user"
python3 "$WNIX_SUPPORT" clone "$target" -- "$repo" "$repo_path" "$user"
printf 'wnix is installed. Reboot and sign in as %s.\n' "$user"
