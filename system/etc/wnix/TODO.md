Wnix on ix    /    next steps

This build boots to a privileged TTY with Nix. Your installer choices are
in /etc/wnix/preferences. Read /etc/ix-ports for the twelve base ports.

[ ] Provide a regular user and login, limit agent privileges and test
    secure updates. Treat this machine as a single-user development system.
[ ] Add pacman under /pkg/arch and Portage under /pkg/gentoo. Keep each
    distro's database, hooks, loader and libraries inside its own root.
[ ] Offer Hyprland and Cinnamon sessions with a TTY recovery path.
    Make Omarchy settings opt-in and retain a stock session.
[ ] Add an explicit Wi-Fi save/forget option and more firmware. Test
    WPA3, enterprise Wi-Fi, USB adapters, suspend and reconnect.
[ ] Expand the Nix mappings in the Omarchy catalog. Verify actual commands,
    runtime libraries and licensing before promoting source-only entries.
[ ] Pin and verify every build input, including the Arch live environment.

Try lord wifi, lord connect, lord packages agent or lord pkg help.
The ix recipes are in /src/ix. The Wnix build and tests belong in
https://github.com/new-human-shell/wnix. Check the revision before editing.
