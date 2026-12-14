{ lib, modulesPath, pkgs, ... }:

{
  imports = [
    ./iso-common.nix
    (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix")
  ];

  image.baseName = lib.mkForce "wnix-minimal";
  isoImage.volumeID = lib.mkForce "wnix-ark-minimal-${pkgs.stdenv.hostPlatform.uname.processor}";
}
