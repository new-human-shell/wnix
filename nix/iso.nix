{ config, lib, modulesPath, pkgs, targetSystem, source, ... }:

let
  theme = pkgs.runCommand "wnix-grub-theme" { nativeBuildInputs = [ pkgs.grub2_efi ]; } ''
    mkdir -p "$out"
    cp ${../installer/theme.txt} "$out/theme.txt"
    for size in 18 48; do
      grub-mkfont -s "$size" -n Wnix -r 0x20-0x7e,0x3b9-0x3c7 \
        -o "$out/$size.pf2" ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono-Bold.ttf
    done
  '';
  splash = pkgs.runCommand "wnix-boot.png" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    magick -size 800x600 xc:'#141721' \
      -font ${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono-Bold.ttf \
      -pointsize 18 -fill '#94e2cb' -gravity southwest \
      -annotate +36+32 'unix -> nix -> ix    /    Coming soon: ιχ' PNG24:"$out"
  '';
  installer = pkgs.writeShellApplication {
    name = "wnix-install";
    runtimeInputs = with pkgs; [
      btrfs-progs coreutils cryptsetup dosfstools util-linux systemd
      config.system.build.nixos-install nixos-enter
    ];
    text = ''
      exec ${pkgs.python3}/bin/python3 -I ${../installer/configurator.py} \
        ${targetSystem} ${source} "$@"
    '';
  };

  configurator = tty: serial: {
    description = "wnix / Double Unix installer";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-user-sessions.service" "register-nix-paths.service" "plymouth-quit-wait.service" ];
    before = [ "greetd.service" ];
    conflicts = [ "greetd.service" ];
    unitConfig.ConditionKernelCommandLine = if serial then "wnix.serial" else "!wnix.serial";
    serviceConfig = {
      Type = "idle";
      ExecStart = "${installer}/bin/wnix-install";
      StandardInput = "tty-force";
      StandardOutput = "tty";
      StandardError = "tty";
      TTYPath = "/dev/${tty}";
      TTYReset = true;
      TTYVHangup = true;
      Restart = "on-failure";
    };
    environment = {
      HOME = "/root";
      TERM = if serial then "vt100" else "linux";
      PATH = lib.mkForce "/run/current-system/sw/bin";
    };
  };
in
{
  imports = [ (modulesPath + "/installer/cd-dvd/iso-image.nix") ];

  image.baseName = lib.mkForce "wnix";
  system.nixos.label = "live";
  system.nixos.variantName = "Double Unix live installer";
  isoImage = {
    volumeID = "WNIX_LIVE";
    makeEfiBootable = true;
    makeUsbBootable = true;
    appendToMenuLabel = " / Try or install Double Unix";
    grubTheme = theme;
    splashImage = splash;
    efiSplashImage = splash;
    syslinuxTheme = ''
      MENU TITLE wnix  /  Double Unix
      MENU RESOLUTION 800 600
      MENU ROWS 8
      MENU COLOR title  1;36;40 #ff94e2cb #00000000 none
      MENU COLOR unsel 37;40   #ffdae2f3 #00000000 none
      MENU COLOR sel   30;46   #ff141721 #ff94e2cb none
    '';
    squashfsCompression = "zstd -Xcompression-level 3";
    storeContents = [ targetSystem ];
  };

  hardware.enableAllHardware = true;
  boot.loader.timeout = lib.mkForce 5;
  boot.kernelParams = [ "quiet" "systemd.show_status=auto" ];
  console.font = "LatGrkCyr-8x16";

  # Just try runs entirely from the USB. Let the user start the very same
  # configurator from the desktop. These privileges never reach the target.
  security.sudo.wheelNeedsPassword = false;
  environment.systemPackages = [
    installer
    (pkgs.makeDesktopItem {
      name = "wnix-install";
      desktopName = "Install wnix";
      comment = "Install Double Unix from this live USB";
      icon = "drive-harddisk";
      exec = "${pkgs.foot}/bin/foot --title=wnix /run/wrappers/bin/sudo ${installer}/bin/wnix-install";
      categories = [ "System" ];
    })
  ];
  systemd.services = {
    "getty@tty1".enable = false;
    "serial-getty@ttyS0".enable = false;
    wnix-configurator = configurator "tty1" false;
    wnix-configurator-serial = configurator "ttyS0" true;
  };
}
