args@{ config, pkgs, lib, ... }:
let
  live = args.live or false;
  nixpkgs = import ./source.nix;
  desktop = pkgs.callPackage ./runtime.nix {};
  catalog = import ./packages.nix { inherit pkgs; };
  choices = builtins.fromJSON (builtins.readFile ./choices.json);
  names = lib.subtractLists choices.remove (builtins.attrNames catalog.byName);
  apps = map (name: catalog.byName.${name}) names;
  additions = map (name: lib.attrByPath (lib.splitString "." name)
    (throw "Unknown Nix package: ${name}") pkgs) choices.add;
  fonts = with pkgs; [ desktop dejavu_fonts noto-fonts noto-fonts-color-emoji noto-fonts-cjk-sans
    nerd-fonts.jetbrains-mono font-awesome maple-mono.NF-CN ];
  # NixOS manages these as services or desktop prerequisites.
  required = with pkgs; [
    desktop bash coreutils dbus git curl jq gum perl file less procps libnotify
    gawk gnused gnutar gzip gnugrep ripgrep which util-linux findutils rsync
    pciutils usbutils gsettings-desktop-schemas xdg-utils xdg-user-dirs
    imagemagick psmisc libsecret zip unzip linux-firmware
    (python3.withPackages (p: [ p.pygobject3 p.pycairo ]))
    hyprland quickshell foot xdg-terminal-exec wireplumber pipewire
    voxtype wl-clipboard wtype hyprpolkitagent
  ];
  # One inventory serves both the command line and the shell's guard batch.
  inventory = lib.unique (names ++ choices.add ++ map lib.getName required
    ++ [ "omarchy" "omarchy-settings" "wnix" "nix" ]);
in {
  imports = [ ./voice.nix ];
  assertions = [
    { assertion = catalog.missing == [];
      message = "Unmapped packages: ${lib.concatStringsSep " " catalog.missing}"; }
  ];
  system.stateVersion = "26.11";
  system.nixos = {
    distroId = "wnix";
    distroName = "wnix";
    vendorName = "Double Unix";
    extraOSReleaseArgs.PRETTY_NAME = "wnix (Double Unix)";
  };
  networking.hostName = lib.mkDefault "wnix";
  networking.networkmanager.enable = true;
  networking.firewall.enable = true;
  hardware.enableRedistributableFirmware = true;
  hardware.bluetooth.enable = true;
  hardware.graphics.enable = true;
  services = {
    dbus.enable = true;
    gnome.gnome-keyring.enable = true;
    upower.enable = true;
    power-profiles-daemon.enable = true;
    udisks2.enable = true;
    gvfs.enable = true;
    printing.enable = true;
    avahi = { enable = true; nssmdns4 = true; };
    pipewire = { enable = true; pulse.enable = true; alsa.enable = true; };
  };
  security = {
    rtkit.enable = true;
    polkit.enable = true;
    pam.services.greetd.enableGnomeKeyring = true;
    pam.services.hyprlock = {};
  };
  programs.hyprland.enable = true;
  programs.dconf.enable = true;
  programs.bash.completion.enable = true;
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  virtualisation.docker.enable = true;
  fonts.packages = fonts;
  users.mutableUsers = true;
  users.users.wnix = {
    isNormalUser = true;
    description = "Double Unix";
    extraGroups = [ "wheel" "networkmanager" "video" "audio" ];
  };
  services.greetd = {
    enable = true;
    settings = {
      default_session.command = "/usr/share/omarchy/default/splash/greeter wnix";
    } // lib.optionalAttrs live {
      initial_session = {
        user = "wnix";
        command = "/usr/share/omarchy/default/splash/login-session";
      };
    };
  };
  systemd.services.greetd.wantedBy = lib.mkIf live (lib.mkForce []);
  systemd.packages = [ desktop catalog.byName.owe catalog.byName.superwhisper-bin ];
  systemd.tmpfiles.rules = [
    "L+ /usr/share/omarchy - - - - /run/current-system/sw/share/omarchy"
    "L+ /usr/share/superwhisper - - - - /run/current-system/sw/share/superwhisper"
    "L+ /usr/share/zoneinfo - - - - ${pkgs.tzdata}/share/zoneinfo"
    "L+ /bin/bash - - - - /run/current-system/sw/bin/bash"
  ];
  nixpkgs.config.allowUnfree = true;
  nix = {
    settings.experimental-features = [ "nix-command" "flakes" ];
    nixPath = [ "nixpkgs=${nixpkgs}" "nixos-config=/etc/nixos/configuration.nix" ];
    registry.nixpkgs.to = { type = "path"; path = toString nixpkgs; };
  };
  environment = {
    etc."wnix/defaults".text = lib.concatLines (builtins.attrNames catalog.byName);
    etc."wnix/owners.json".text = builtins.toJSON (lib.genAttrs names (name: toString catalog.byName.${name}));
    etc."wnix/packages".text = lib.concatLines inventory;
    etc."wnix/revision".text = (builtins.fromJSON (builtins.readFile ./pin.json)).rev + "\n";
    etc."xdg/hyprland-xdg-terminals.list".source = ../omarchy/default/xdg-terminal-exec/hyprland-xdg-terminals.list;
    sessionVariables.OMARCHY_PATH = "/usr/share/omarchy";
    profiles = [ "$HOME/.local/state/nix/profiles/wnix" ];
    pathsToLink = [
      "/share/omarchy" "/share/superwhisper" "/share/fcitx5" "/share/folio"
      "/opt/superwhisper" "/lib/omarchy" "/lib/omarchy-hyprland-titlebars"
      "/lib/omarchy-screensaver" "/lib/omarchy-splash" "/share/xdg-desktop-portal"
    ];
    systemPackages = lib.unique (required ++ apps ++ additions);
  };
}
