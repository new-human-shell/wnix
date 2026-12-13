# wnix (doubleunix)

wnix is the Root Enterprise's NixOS derivative. We're running wnix while we
await the anointed operating system, [ix (ιχ)](https://github.com/new-human-shell/ix).
Ark builds the wnix installer images. The
[Horeb boot prototype](https://github.com/yhwhs-sacred-landfill/ix-2) lives in the archive.

## Build Ark

Inside a Root Enterprise checkout, run `make -C src/new-human-shell/wnix`.
For a standalone checkout, clone
`https://github.com/new-human-shell/wnix.git`, enter the directory, and run
the same build targets.

```sh
make          # Graphical ISO
make minimal  # Standalone terminal ISO
make both     # Both images
```

Run `make install` to install the `wnix` image builder into a Unix prefix.

The build fetches Nixpkgs under `src/`. It uses a complete local Root Enterprise
checkout for the live files when available. A standalone build needs GitHub
access to clone the private workspace into `src/root-enterprise`.
Set `NIXPKGS` or `ROOT_ENTERPRISE` to use other local checkouts.
`make pull` fast-forwards the source checkouts.
Set `WNIX_YHWH_SOURCES` to a directory of sibling
modular YHWH checkouts to build against local code. A development image
includes copies of those public app sources so the installer can also use
them. QDE uses a private source repository. Build its optional Nix package
with `WNIX_YHWH_SOURCES` pointed at the parent of an authorized checkout.
When advancing Nixpkgs for a release, refresh the installed
configuration's pin with `nix flake update nixpkgs --flake path:./template`.

## Boot and install

Run `yhwh open wnix` or `wnix open` to boot Wnix in QEMU. The launcher
uses an existing graphical ISO in the checkout or image cache, or builds
one when neither has it. Use `--iso FILE` to select an image yourself.
The VM uses a disposable 32 GiB virtual disk. Use `--memory SIZE` and
`--cpus COUNT` to change the guest resources, or `--headless` for a serial
console. The x86-64 QEMU system emulator and `qemu-img` must be on PATH.

The graphical image is in `result/iso/` and the smaller terminal image is in
`result-minimal/iso/`. Both support BIOS and UEFI. Use `lsblk` to identify the
USB, then replace `/dev/sdX` with its whole-device path. Writing the image erases
the selected USB drive.

```sh
sudo dd if=result/iso/wnix-graphical-x86_64-linux.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

Boot the graphical image to open Calamares. Choose a desktop or a text login,
expand package groups or search Nixpkgs, then decide which gods to install.
The **YHWH’s Strongly Encouraged Family** group shows the launcher and
required El, Shaddai, and Three packages, plus optional desktop interfaces.
The **Selected** tab lists the packages to install. The **Root Enterprise**
group includes `root-exec`, the packaged commands from the exec repository.
Both live images include `gits`, `makes`, and the Root Enterprise files under
`/etc/root-enterprise`.

For a manual install, use the **Minimal shell** boot entry or the standalone
terminal image. Connect to the network and mount the target filesystems at
`/mnt`. On UEFI machines, mount the EFI system partition at `/mnt/boot`.
To dual-boot with an existing systemd-boot NixOS installation, reuse its EFI
system partition without formatting it. The systemd-boot menu lists the new
system as wnix. Run `sudo wnix-install` to detect the hardware and edit
`configuration.nix` and `selections.nix`.
[NixOS installation manual](https://nixos.org/manual/nixos/stable/)

## After installation

Your system configuration is a Git repository at `~/wnix`. Account and machine
settings live in `configuration.nix`, and desktop, package, god, and personal
repository choices live in `selections.nix`. Run `make check` to evaluate the
configuration and `make` to switch.

When updating an existing overlay, select `yhwh-gtk` for the GTK workspace in
`selections.nix`.

If you entered personal GitHub repositories, run `wnix-get-personal` to clone
them under `~/src/<owner>/<repo>`. Git uses your own GitHub credentials for
private repositories. When a repository name is available, the command also
links it at `~/src/<repo>` so it can join your shell.

`~/.bashrc` links to `~/root/etc/bashrc`, which you can edit directly. The
starter loads each `~/src/<repo>/etc/bashrc` in alphabetical order and adds
the repositories' `bin`, `lib/*sh`, and `lib/*sh/completions` directories to
`PATH`. Run a command by name or use `import name` to load `name.sh` in
the current shell. Existing `~/root/etc/bashrc` files are kept. Home Manager
backs up an existing unmanaged `~/.bashrc` before linking the new startup.

`nix shell wnix#yhwh` runs YHWH from the live or installed package set. Add
your own package recipes to `~/wnix/overlay/default.nix`.
