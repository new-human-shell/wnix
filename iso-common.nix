{ config, lib, pkgs, ... }:

let
  graphical = config.services.desktopManager.plasma6.enable;
  installer = pkgs.callPackage ./installer/package.nix { inherit graphical; liveMedia = true; };
  logo = pkgs.callPackage ./installer/logo.nix { };
  splash = name: background: accent:
    pkgs.runCommand "wnix-${name}.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
      magick -size 800x600 xc:'${background}' \
        -fill '${accent}' -draw 'rectangle 54,26 746,28' \
        -draw 'rectangle 54,515 608,516' \
        \( ${logo} -resize 112x112 \) \
        -gravity southeast -geometry +44+42 -composite PNG24:"$out"
    '';
in
{
  system.nixos = {
    distroId = "wnix";
    distroName = "wnix";
    vendorId = "root-enterprise";
    vendorName = "Root Enterprise";
    variantName = "Ark installer";
    extraOSReleaseArgs.ID_LIKE = "nixos";
  };

  isoImage = {
    volumeID = "wnix-ark-${pkgs.stdenv.hostPlatform.uname.processor}";
    appendToMenuLabel = " Ark Installer";
    efiSplashImage = splash "efi" "#ece2d0" "#8d7137";
    grubTheme = null;
    splashImage = splash "bios" "#111a1e" "#d5b16f";
    squashfsCompression = "zstd -Xcompression-level 6";
    syslinuxTheme = ''
      MENU TITLE WNIX / ARK
      MENU RESOLUTION 800 600
      MENU CLEAR
      MENU ROWS 6
      MENU COLOR title  1;33;40 #ffd5b16f #00000000 none
      MENU COLOR unsel 37;40   #ffe7e3d8 #00000000 none
      MENU COLOR sel   30;43   #ff111a1e #ffd5b16f none
    '';
  };

  boot.kernelParams = [ "console=tty0" "console=ttyS0,115200n8" ];
  boot.plymouth.logo = pkgs.runCommand "wnix-plymouth.png" {
    nativeBuildInputs = [ pkgs.imagemagick ];
  } ''
    magick ${logo} -resize 48x48 PNG24:"$out"
  '';
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  system.build.wnixInstaller = installer;
  environment.systemPackages = [ installer ];
  services.getty.greetingLine = "wnix · Ark installer";
  services.getty.helpLine = lib.mkAfter ''

    Mount the target filesystems under /mnt, then run sudo wnix-install.
    ${lib.optionalString graphical "Use the Wnix Installer for graphical installation."}
  '';
}
