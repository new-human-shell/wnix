Wnix on ix    /    first steps

Cinnamon starts at a graphical login. Enter the account and password you
chose during installation. Use sudo for administration. Open Wnix Quick
Start in the menu, or press Ctrl+Alt+T to open a terminal. Ctrl+F9 copies
the full screen. Ctrl+Shift+F9 copies a selected region. Paste with Ctrl+V.
For Wi-Fi, use the Cinnamon network menu or run lord wifi.

To dictate in Cinnamon, focus a text field, hold Right Alt until recording
starts, speak in English and release to type. Voxtype runs locally. Check
it with voxtype status. Edit ~/.config/voxtype/config.toml and run
systemctl --user restart voxtype to change settings.

Cinnamon uses the Arch environment as its desktop root. The underlying ix
base is mounted on /ix. Update the desktop with sudo pacman -Syu.
Console-only installations and console recovery run as root after disk
unlock. Anyone who boots an unencrypted console has administrator access.

Run lord pkg setup to check the package manager selected during installation.
Use lord pkg install NAME and lord pkg run COMMAND, or enter lord pkg shell.
Nix profiles are under /pkg/nix. The store stays at /nix/store.
In console mode, Arch packages live in /pkg/arch and Gentoo in /pkg/gentoo.
Gentoo setup verifies a signed amd64 OpenRC stage3 download. Connect to the
network, run lord pkg setup and then lord pkg sync. Allow several GiB for
the package tree and source builds. Use only trusted packages and scripts.
The console chroots share devices and the kernel with the rest of Wnix.

Next steps
[ ] Add regular logins to console-only installs and limit agent privileges.
[ ] Offer Hyprland with optional Omarchy settings and a stock session.
[ ] Add Wi-Fi save and forget options to the ix console. Test WPA3,
    enterprise Wi-Fi, USB adapters, suspend and reconnect.
[ ] Expand the Omarchy catalog beyond reviewed Nix mappings. Verify actual
    commands, runtime libraries and licensing before promoting source entries.
[ ] Support adding another distro environment after installation.
[ ] Pin and verify every build input, including the Arch live environment.

Try lord wifi, lord connect, lord packages agent or lord pkg help.
The twelve base ports are listed in /etc/ix-ports on the console or
/ix/etc/ix-ports in Cinnamon. The recipes are in the base tree at /src/ix.
