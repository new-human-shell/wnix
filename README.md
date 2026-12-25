# ~ @  wnix

Wnix is the Omarchy fork. It combines the [twelve ix ports](vendor/ix/logos)
with an offline catalog of Omarchy tools and a choice of Nix, Arch pacman or
Gentoo Portage. One offline installer offers three environments.

| Choose | Boots into | Package management |
| --- | --- | --- |
| Wnix console | Text console with Wi-Fi, Codex and the `lord` menu | Nix by default, pacman or Gentoo |
| Wnix Cinnamon | Graphical login and Cinnamon with a browser, file manager and terminal | Nix by default, pacman or Gentoo. Arch maintains the desktop. |
| ix base system | Minimal twelve-port system with its own loader and installer | Standalone ix tools, no Wnix menu |

**Development image.** Cinnamon creates a regular account with sudo.
The Wnix recovery console and console-only installs give direct root access.
On a plain root partition, someone with physical access can boot straight
into that console. Use LUKS for disk protection. Agents run with your
privileges. Start with a disposable VM and keep backups. The image targets
x86-64 UEFI with Secure Boot disabled.

## Build

On an up-to-date x86-64 Arch or Omarchy host, install the build tools and
run the build as your normal user in a checkout without spaces in its path.

```sh
sudo pacman -S --needed base-devel archiso arch-install-scripts grub musl bc cpio git curl python unzip cryptsetup openssl
make iso
sha256sum -c wnix.iso.sha256
```

Use archiso 92 or compatible, an up-to-date pacman keyring, a working
mirror and subordinate UID/GID ranges. Check with
`unshare --map-auto --map-root-user -- id`. Allow at least 25 GiB of free disk space.
The first build downloads source archives and binaries and compiles Linux.
`JOBS=4 make iso` limits parallel compilation. `make root` stages ix at
`vendor/ix/mnt`. `make clean` removes the image and compiled port outputs.
The default `make` target also produces the ignored `wnix.iso` in this directory.
The full build creates a separate Arch root with pacstrap, packs the configured
desktop and includes it on the live medium. Use `CINNAMON=0 make iso` for
a smaller image containing just Wnix console and the independent ix installer.

## Install

1. Boot the image in a VM or write it to a spare **whole USB device** after
   checking its model and size. Writing the image erases that USB device.
   In the firmware boot menu choose the UEFI USB device. In GRUB choose
   **Live USB and installer**.
   If the display goes blank after GRUB, reboot and choose **Live USB
   (basic graphics)** to keep the firmware display mode with `nomodeset`.
   This choice only affects the live installer.
2. Choose a system. **Wnix Cinnamon** gives you a graphical desktop.
   Press Enter to keep Nix as your preferred package manager or select
   pacman or Gentoo. Choose a login name and enter a password twice.
   This password is separate from your disk passphrase. **Wnix console**
   skips the login setup. **ix base system** opens its own installer and
   writes only the standalone ix system. All three can install offline.
   At Wnix menus, use `wifi` to connect, `codex` or `claude` to sign in, `shell` for Bash or `q` to cancel.
   Wi-Fi credentials stay in the live session.
3. For Wnix, select **Existing partition** to keep the other operating systems.
   The ix installer opens the partition picker directly. Select an empty
   ext4 or Btrfs partition on a GPT disk, then select the
   existing FAT32 EFI partition. An empty filesystem inside LUKS works too.
   Review the device paths and labels. Type the root device path and enter
   the existing passphrase if prompted. This path preserves the LUKS header,
   filesystem and EFI contents. A nonempty filesystem stops installation.
   A blank partition requires an explicit format choice and erase confirmation.
4. Reboot without the USB. Choose **Wnix** or **ix** from the boot menu.
   Unlock the root if encrypted. A Cinnamon installation starts its graphical
   login by default. The second Wnix boot menu provides console recovery.

Use a unique short GPT partition name for the root, such as `ix` or
`WnixOS`, and a unique FAT label on the EFI partition, such as `EFI`.
An existing volume label can identify a root with no GPT name. The wizard
accepts Linux partitions of at least 2 GiB for the console and 8 GiB
for Cinnamon. For a desktop, allow at least 16 GiB for updates and extra
software, more for Gentoo builds. The Cinnamon installer checks free EFI
space before formatting partitions. Use a separate empty root for each OS you want to keep.
Both Wnix choices share the Wnix loader path, so choose one per ESP.
Standalone ix has a separate loader under `/EFI/ix/`.

**Empty disk** creates GPT, a 512 MiB EFI partition and an ext4 root on
an unused drive of at least 4 GiB, or 9 GiB for Cinnamon. Confirm the disk and partition formats
separately. **Advanced** opens the xp installer for partition editing,
explicit formatting and optional encrypted data mounts.

### Shared boot menu

The installer reserves `/EFI/WnixOS/wnix.efi` and writes a systemd-boot
entry at `/loader/entries/wnix-os.conf`. It appends the firmware option
after existing entries. It refuses to replace an existing WnixOS folder.
Only a completely empty ESP receives the fallback loader. On a shared
ESP the original fallback and independent ix and legacy wnix files stay
in place. To load the installed entry from a GRUB configuration on that ESP,
set GRUB's root to the ESP and include the following lines.

```grub
if [ -f /EFI/WnixOS/grub.cfg ]; then
    source /EFI/WnixOS/grub.cfg
fi
```

To start the installer from an ISO on an encrypted Btrfs partition, copy
`arch/boot/x86_64/vmlinuz-linux` and `arch/boot/x86_64/initramfs-linux.img`
from the same build to a dedicated installer directory on the ESP.
Adjust the following paths and unique partition name for your machine.
The installer copies its live filesystem to RAM and closes the temporary
`wnix_iso` mapping before showing the storage picker.

```grub
menuentry 'Wnix installer' {
    search --no-floppy --label --set=root EFI
    linux /EFI/WnixInstaller/vmlinuz-linux cryptdevice=PARTLABEL=Desktop:wnix_iso img_dev=/dev/mapper/wnix_iso img_loop=/wnix.iso archisobasedir=arch copytoram=y cow_spacesize=50% systemd.firstboot=no systemd.wants=xp-live@tty1.service loglevel=4 console=tty1
    initrd /EFI/WnixInstaller/initramfs-linux.img
}
```

## Cinnamon

Log in with the account you created during installation. Use NetworkManager
in the panel to connect to Wi-Fi. Press Ctrl+F9 to copy the whole screen
or Ctrl+Shift+F9 to select an area, then paste with Ctrl+V. Use Alt+Tab
to switch windows and Escape to cancel the switch.

### Dictate with Right Alt

Focus a text field. Hold **Right Alt** for about a third of a second, wait
for the recording notification, speak in English, then release to type.
Keep the field focused until the text appears. Use Left Alt for shortcuts.
Select a microphone in Sound Settings. Each recording stops after 60 seconds.

[Voxtype](omarchy/manual/15-text-extraction-dictation.md) uses Whisper
`base.en` locally. The desktop includes the program and model for offline
use. Check `voxtype status`, or run `voxtype record toggle` twice to
start and stop from the terminal. Edit `~/.config/voxtype/config.toml`
and run `systemctl --user restart voxtype` to change settings.
To turn dictation off, run `systemctl --user mask --now voxtype.service`.
To restore it, run `systemctl --user unmask voxtype.service` followed by
`systemctl --user start voxtype.service`.

The [Right Alt handler](tools/cinnamon/wnix-talk.c) uses X11. A tap still
passes through to the active keyboard layout. The [model and CPU builds](tools/cinnamon/talk.env)
are pinned by SHA-256. Update the pins and [defaults](tools/cinnamon/voxtype.toml)
before `make iso` to change what new installations receive.

### Desktop packages

Press Ctrl+Alt+T to open a terminal and run `lord pkg manager`
to check your selected manager. `lord pkg install NAME` uses that choice.
The desktop itself is an Arch system stored in `/pkg/arch` on the underlying
Wnix volume. It boots its own Linux kernel and systemd, with the console
installation mounted at `/ix`. The two environments share the Nix store.
The desktop initializes its own pacman trust database on first boot.
Allow a little extra time for the first login while Wnix registers the
bundled Nix store and prepares the local package signing keys.

Use `sudo pacman -Syu` for desktop and kernel updates regardless of your
preferred tool installer. The Linux preset regenerates the desktop
initramfs. Its post hook mounts the EFI volume by label at `/efi`, updates
the kernel and initramfs under `/EFI/WnixOS`, and releases the mount if
it opened it. If that step fails, check the label and free space on the
EFI volume and run `sudo mkinitcpio -p linux` before rebooting. The
console recovery option uses a separate kernel and initramfs.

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

`lord packages` searches the offline Omarchy catalog. Reviewed catalog
mappings use Nix. Source entries show project and fork links.

```sh
lord pkg manager
lord pkg setup
lord pkg install jq
lord pkg run jq --version
lord pkg shell
```

The installer seeds the selected environment. Nix is always available,
with its store under `/nix/store` and the profile at `/pkg/nix/default`.
Use `lord pkg nix install NAME` to explicitly choose Nix. The Arch option
copies the package-managed base to `/pkg/arch` offline. The Gentoo option
installs the tools to verify and unpack a signed amd64 stage3 in
`/pkg/gentoo` on first use. Connect to the network before running
`lord pkg setup` for Gentoo. Run `lord pkg sync` for updates. Both
environments run as root in a chroot and share the host kernel and devices.

## Test

```sh
sudo pacman -S --needed qemu-system-x86 edk2-ovmf python-pexpect
make test
make try
make smoke
SHARED=1 make smoke
CINNAMON=1 make smoke
python3 -B tests/ix_base.py
IX_PLAIN=1 python3 -B tests/ix_base.py
ADVANCED=1 MANAGER=nix make smoke
PLAIN=1 MANAGER=emerge make smoke
python -B vendor/xp/tests/uefi.py wnix.iso
python -B vendor/xp/tests/uefi.py --grub wnix.iso
PLAIN=1 WIFI=1 make smoke
```

Run `make try` in a terminal to install automatically to a disposable,
unencrypted VM and land at the Wnix prompt. Press Ctrl-] to discard the VM.
Keep real credentials out of this throwaway session.

The smoke tests boot the ISO as read-only USB media with a private copy
of OVMF variables and a disposable 8 GiB disk. The default covers encrypted
setup. The shared test reuses empty Btrfs inside LUKS and checks EFI files,
boot order, both original filesystem identities and pacman. The Cinnamon
smoke test uses a 13 GiB temporary disk, creates a disposable account,
checks the desktop boot files and verifies console recovery. Advanced tests
check a separate encrypted data partition. The Wi-Fi test uses two simulated radios and a
temporary access point. Add `ONLINE=1` for a networked fzf installation
or `VERBOSE=1` for guest output. Override firmware paths with
`OVMF_CODE` and `OVMF_VARS` if necessary.

The `tests/ix_base.py` checks install and boot of both Wnix and ix on one
EFI partition. Run `tests/cinnamon-session` to check screenshot shortcuts,
the Qt clipboard and Alt+Tab in a disposable Xvfb session. This optional
test needs Cinnamon, xorg-server-xvfb, xorg-xauth, xdotool and qt6-base.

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
