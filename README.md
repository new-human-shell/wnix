# wnix (doubleunix)

Wnix is the Root Enterprise's NixOS-based system. Ark is its installer. The
graphical ISO uses the standard NixOS Calamares flow and adds an optional
configuration checkout.

## Build and boot the ISO

Clone [new-human-shell/wnix](https://github.com/new-human-shell/wnix) on a
Linux machine with Nix, Git, and GNU Make. Run these commands from the checkout.

```sh
make          # wnix.iso
make minimal  # wnix-minimal.iso
```

The images target x86-64 and support BIOS and UEFI. The first build fetches
the revision in `nixpkgs.rev` into `src/nixpkgs`. To use a different checkout,
run `make NIXPKGS=/path/to/nixpkgs`. Run `bin/wnix open` to try the graphical
image in QEMU with a disposable disk. Use `--iso FILE` to try another image.

## Install from the ISO

Boot `wnix.iso` and open **Wnix Installer**. Follow the usual NixOS screens
for the location, keyboard, partitions, desktop environment, and account.
On the configuration repository page, enter a public GitHub HTTPS URL
or `owner/repo` and an absolute destination such as `/home/you/nix`. The
path is on the system being installed. Leave those fields blank to skip.

On UEFI, Wnix uses GRUB and registers a firmware entry called `wnix`. It
keeps its loader in `EFI/wnix` and its GRUB files in `/boot/wnix`. To reuse
the EFI system partition, use manual partitioning, mount the existing FAT
partition at `/boot`, and leave its format box unchecked.

## Install from Linux

On a running Linux system with Nix, build Ark from this checkout.

```sh
make source
nix-build -A wnix -o result-ark
./result-ark/bin/wnix-ark --help
```

Ark's terminal installer uses the target filesystems you mount. For example,
mount the future root at `/mnt` and the EFI system partition at `/mnt/boot`.
Then run `sudo ./result-ark/bin/wnix-install --root /mnt`. For a different EFI
mount such as `/mnt/boot/efi`, use `--esp /boot/efi`. For BIOS, specify the
target boot disk with `--bios-disk`. The installer asks for the login name and
optional configuration repository, opens the generated NixOS configuration
for review, and asks for confirmation before installing. Pass `--prepare`
to generate the configuration and exit.

Choose the **Minimal shell** boot entry to run `sudo wnix-install` from the ISO.

NixOS users can add the `wnix` derivation to `environment.systemPackages`.
The graphical entry point is `wnix-ark` and the desktop item is **Wnix Installer**.
The graphical installer uses polkit's `pkexec` wrapper and the KPMCore
system service, which NixOS can enable via `security.polkit.enablePkexecWrapper`
and `programs.partition-manager.enable`.

On a running UEFI system, choose **Manual partitioning** to install beside
the current system. Run `sudo lsblk -p -o NAME,SIZE,FSTYPE,MOUNTPOINTS`
to match the path in the picker to the intended disk. Select an unmounted
partition and use **Edit** to assign it to `/`. An unmounted partition
can still contain data. Formatting it erases that data.

Ark marks mounted partitions, active swap and open mappings **in use**.
To share the mounted EFI system partition, select it, click **Edit** and
confirm reuse at `/boot` without formatting. If you change the disks or
mounts while Ark is open, restart it to scan again. Boot the ISO for
volume group management or to replace the running system.

## After installation

Ark installs the generated NixOS configuration in `/etc/nixos` and includes
itself in the installed system. A GitHub repository you supplied is checked
out at the chosen location and owned by the new login account. To switch to
your repository, bring over the generated hardware and Wnix boot settings,
review the combined configuration, then rebuild using the repository's
usual command. For a flake, that is typically
`sudo nixos-rebuild switch --flake /path/to/nix#hostname`.
