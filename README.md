# ~ @  wnix

A USB installer for a small [ix](https://github.com/new-human-shell/ix) system.
The live USB uses Arch Linux. The installed system boots directly into a
TTY with the [twelve ix ports](vendor/ix/logos), a Wi-Fi menu, Codex and Nix.
The Omarchy source tree is here for borrowing and porting.

**Development image.** The console has unrestricted root access after
unlock. The plain install has no login barrier. Agents run with your
privileges. Start with a disposable VM and keep backups. The image targets
x86-64 UEFI with Secure Boot disabled.

## Build

On an up-to-date x86-64 Arch or Omarchy host, install the build tools and
run the build as your normal user in a checkout without spaces in its path.

```sh
sudo pacman -S --needed base-devel archiso grub musl bc cpio git curl python unzip cryptsetup
make iso
sha256sum -c wnix.iso.sha256
```

Use archiso 92 or compatible, an up-to-date pacman keyring, a working
mirror and subordinate UID/GID ranges. Check with
`unshare --map-auto --map-root-user -- id`. Allow several GB of disk space.
The first build downloads source archives and binaries and compiles Linux.
`JOBS=4 make iso` limits parallel compilation. `make root` stages ix at
`vendor/ix/mnt`. `make clean` removes the image and compiled port outputs.
The default `make` target also produces the ignored `wnix.iso` in this directory.

## Install

1. Boot the image in a VM or write it to a spare **whole** USB device after
   checking its model and size. This erases that USB device. Select
   **Install ix** or **Serial installer** in the UEFI menu.
2. Choose the console and Nix. **Hyprland, Cinnamon, pacman and emerge
   are saved requests only.** Every installation runs the console and
   Nix. Type `wifi` for NetworkManager, `shell` for Bash, or `q` to cancel
   at a numbered prompt. Installation is offline. Live Wi-Fi credentials
   stay on the USB session.
3. Guided setup requires an empty disk of at least 4 GiB. Check the model,
   size and path before confirming. It creates a GPT, a 512 MiB EFI
   partition and an ext4 root. Encryption with LUKS2 is the default.
   Confirm the disk and both partition formats separately. Manual setup
   uses [xp](https://github.com/new-human-shell/xp) for existing partitions,
   shared EFI, Btrfs and LUKS data. Never format an ESP you want to share.
4. After success, reboot without the USB. Choose **ix** in firmware if
   another OS boots first. The loader lives at `/EFI/ix/ix.efi`.

## At the console

Run `lord` and press Tab for completions. In ash, completion is inside the
menu. Bash users can source `/etc/lord.sh`. Wired DHCP starts automatically.
With no default route, ix offers Wi-Fi if it finds a radio.

```sh
lord wifi
lord connect codex
lord connect claude
lord packages agent
lord packages show herdr
lord packages fork omawrite
lord packages nix
lord packages install fzf
lord pkg history
lord pkg rollback
lord todo
```

The Wi-Fi picker uses WPA2 Personal. It prompts privately and does not save
your passphrase. The ix kernel includes a limited set of drivers and Intel
AX211 SO/GF firmware. Check `wifi scan` and `wifi status` if no network
appears. The live USB supports more hardware than the installed system.

Codex is included. Use device sign-in with a second browser. Claude Code
requires a download on first use, with confirmation and a pinned SHA-256
check. Provider accounts and internet access are required for sign-in.
No agent starts on its own.

`lord packages` searches an offline snapshot of Omarchy recipes and agent
commands. Source entries show project and fork links. Reviewed mappings
call Nix. `lord pkg install NAME` uses the [pinned revision](system/etc/wnix/nixpkgs.rev),
and `lord pkg latest NAME` follows nixos-unstable. The profile is
`/pkg/nix/default`, on PATH after the ix tools. The store remains
`/nix/store` for binary compatibility. This does not turn ix into NixOS.
Reverting a profile affects packages, not files that programs created.

## Test

```sh
sudo pacman -S --needed qemu-system-x86 edk2-ovmf python-pexpect
make test
make try
make smoke
SHARED=1 make smoke
PLAIN=1 WIFI=1 make smoke
```

Run `make try` in a terminal to install automatically to a disposable,
unencrypted VM and land at the ix prompt. Press Ctrl-] to discard the VM.
Keep real credentials out of this throwaway session.

The smoke tests boot the ISO as read-only USB media with a private copy
of OVMF variables and a disposable 8 GiB disk. The default covers encrypted
setup. The shared test checks existing EFI files, boot order, LUKS data
and saved preferences. The Wi-Fi test uses two simulated radios and a
temporary access point. Add `ONLINE=1` for a networked fzf installation
or `VERBOSE=1` for guest output. Override firmware paths with
`OVMF_CODE` and `OVMF_VARS` if necessary.

## Source

* [Omarchy](omarchy/) at `97310cbd2` and [omarchy-iso](https://github.com/omacom/omarchy-iso/tree/0d484f257a6421a6ab468bc8237e699d3397cb03)
  are Git ancestors. The ISO profile derives from Omarchy's. The wizard
  uses xp for ix storage and deployment. Omarchy's desktop, services and
  provisioning scripts stay off the base system.
* [ix](vendor/ix/) at `204060931` and [xp](vendor/xp/) at `2d5efe989`
  are vendored. Port changes include the console startup, local profile,
  source digests and refreshed Alpine dependencies. Recipes and seeds
  are installed under `/src/ix`. They rebuild ix, not the Wnix USB.
* Refresh the catalog with `system/tests/catalog-sync /path/to/omarchy-pkgs /path/to/omarchy`
  using separate upstream checkouts. The importer reads recipes as text.
* [Remaining work](system/etc/wnix/TODO.md) is installed in
  `/etc/wnix/TODO.md`. Preferences are in `/etc/wnix/preferences`.
  The live package mirror, host cryptsetup and some secondary downloads
  are variable. A pinned Nix profile does not make the ISO bit-reproducible.
