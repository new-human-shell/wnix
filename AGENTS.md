# Wnix

Build `wnix.iso` with `make`. Keep the graphical install flow based on
the Calamares and Plasma modules at the revision in `nixpkgs.rev`.
Keep the source fetch independent of the private Root checkout.

Keep Ark's mark as white `~ @` on black in Noto Sans Mono Regular. Render
it in `installer/logo.nix` for Calamares slides and boot media. The
Wnix Installer launcher and window use white `wnix` in Noto Sans Mono
Bold on a dark circle. Edit `installer/wnix-installer.svg` and run
`nix-build -A installerIcon` to preview the desktop and panel assets.

Keep the Ark package usable from the ISO and from an existing Linux
system with Nix. Keep the installed system close to NixOS, with the
`wnix` identity and separate EFI loader and GRUB paths. Test shared ESP
behavior on a disposable virtual disk.

On running UEFI systems, keep disks with mounted partitions visible for
manual installation to an idle sibling. Protect mounted filesystems,
swap and open mappings. Offer a mounted ESP only for reuse without
formatting. Filter empty devices by capacity. Keep Calamares' live-media
cleanup off the host. Test with `python3 -m unittest discover -s tests`
and two disposable NVMe disks, one holding the running root.

Keep the generated machine configuration editable in `/etc/nixos`.
Clone an optional GitHub configuration repository to the path chosen
inside the target system. Let the installer build the generated system
and let the owner review and apply their checkout after boot.
