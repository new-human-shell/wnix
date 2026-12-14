{ config, lib, modulesPath, pkgs, ... }:

let
  installer = config.system.build.wnixInstaller;
  desktopEntry = "${installer}/share/applications/wnix-installer.desktop";
in
{
  imports = [
    ./iso-common.nix
    (modulesPath + "/installer/cd-dvd/installation-cd-graphical-base.nix")
    (modulesPath + "/installer/cd-dvd/installation-cd-graphical-calamares-plasma6.nix")
  ];
  disabledModules = [ "installer/cd-dvd/installation-cd-graphical-calamares.nix" ];

  image.baseName = lib.mkForce "wnix";
  isoImage.configurationName = "(Graphical)";

  security.polkit.enablePkexecWrapper = true;
  programs.partition-manager.enable = true;
  i18n.supportedLocales = [ "all" ];
  environment.systemPackages = [
    (pkgs.makeAutostartItem {
      name = "wnix-installer";
      package = installer;
    })
  ];
  systemd.tmpfiles.settings."10-installer-desktop" = lib.mkForce {
    "/home/nixos/Desktop".d = {
      user = "nixos";
      group = "users";
      mode = "0755";
    };
    "/home/nixos/Desktop/nixos-manual.desktop"."L+".argument =
      "/run/current-system/sw/share/applications/nixos-manual.desktop";
    "/home/nixos/Desktop/gparted.desktop"."L+".argument =
      "${pkgs.gparted}/share/applications/gparted.desktop";
    "/home/nixos/Desktop/wnix-installer.desktop"."L+".argument = desktopEntry;
  };

  specialisation.minimal = {
    inheritParentConfig = false;
    configuration = {
      imports = [
        ./iso-common.nix
        (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
      ];
      isoImage.configurationName = "(Minimal shell)";
    };
  };
}
