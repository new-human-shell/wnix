{ lib, pkgs, ... }:

{
  system.nixos = {
    distroId = "wnix";
    distroName = "wnix";
    vendorId = "root-enterprise";
    vendorName = "Root Enterprise";
    extraOSReleaseArgs.ID_LIKE = "nixos";
  };

  nixpkgs.flake.source = "${lib.cleanSource pkgs.path}";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  security.polkit.enable = true;
  security.polkit.enablePkexecWrapper = true;
  programs.partition-manager.enable = true;

  environment.systemPackages = [
    (pkgs.callPackage ./package.nix { })
    pkgs.git
  ];
}
