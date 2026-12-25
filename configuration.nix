# Installed at /etc/nixos. Edit this file, then run 'sudo nixos-rebuild switch'.
{ ... }:
{
  imports = [ ./nix/system.nix ./nix/disk.nix ];
  networking.hostName = "wnix";
  # Machine-specific settings belong here.
}
