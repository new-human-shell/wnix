{ config, lib, modulesPath, pkgs, ... }:

let
  overlay = lib.cleanSource ./overlay;
  workingSource = import ./overlay/yhwh-local.nix { inherit lib; };
  appNames = [
    "yhwh" "yhwh-el" "yhwh-shaddai" "yhwh-three" "yhwh-baal"
    "yhwh-cinnamon" "yhwh-nemo" "yhwh-obsidian"
  ];
  copyOverlay = target: ''
    cp -R ${overlay} "${target}"
    chmod u+w "${target}"
  '' + lib.concatMapStringsSep "\n" (repo:
    let source = workingSource repo; in lib.optionalString (source != null) ''
      mkdir -p "${target}/source-cache"
      cp -R ${source} "${target}/source-cache/${repo}"
    ''
  ) appNames;
  template = lib.cleanSource ./template;
  rootPayload = import ./root-payload.nix { inherit lib pkgs; };
  installerFiles = pkgs.runCommand "wnix-configuration" { } ''
    mkdir -p "$out"
    cp -R ${template}/. "$out/"
    ${copyOverlay "$out/root-enterprise"}
  '';
  installer = pkgs.writeShellApplication {
    name = "wnix-install";
    runtimeInputs = [ pkgs.coreutils pkgs.gitMinimal pkgs.jq pkgs.nano pkgs.util-linux ];
    text = ''
      export WNIX_TEMPLATE=${installerFiles}
    '' + builtins.readFile ./installer/install.sh;
  };
  system = pkgs.stdenv.hostPlatform.system;
  nixpkgsSource = config.nix.registry.nixpkgs.to.path;
  livePackages = pkgs.runCommand "wnix-live-packages" {
    nativeBuildInputs = [ config.nix.package pkgs.jq ];
  } ''
    mkdir -p "$out"
    ${copyOverlay "$out/overlay"}
    cat > "$out/flake.nix" <<'EOF'
    {
      description = "wnix (doubleunix)";
      inputs.nixpkgs = {
        url = "path:${nixpkgsSource}";
        flake = false;
      };
      outputs = { self, nixpkgs }: {
        legacyPackages.${system} = import nixpkgs {
          system = "${system}";
          overlays = [ (import ./overlay) ];
        };
      };
    }
    EOF
    narHash=$(nix --extra-experimental-features nix-command hash path --store dummy:// ${nixpkgsSource})
    jq -n --arg path ${nixpkgsSource} --arg narHash "$narHash" '
      {version: 7, root: "root", nodes: {
        root: { inputs: { nixpkgs: "nixpkgs" } },
        nixpkgs: {
          flake: false,
          original: {type: "path", $path},
          locked: {type: "path", $path, $narHash}
        }
      }}' > "$out/flake.lock"
  '';
  splash = name: background: accent:
    pkgs.runCommand "wnix-${name}.png" {
      nativeBuildInputs = [ pkgs.imagemagick ];
    } ''
      magick -size 800x600 xc:'${background}' \
        -fill '${accent}' -draw 'rectangle 54,26 746,28' \
        -draw 'rectangle 54,515 608,516' \
        \( ${./installer/yhwh.png} -resize 112x112 \) \
        -gravity southeast -geometry +44+42 -composite PNG24:"$out"
    '';
in
{
  imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-base.nix") ];

  system.nixos = {
    distroId = "wnix";
    # Syslinux uses an eight-bit font for boot menu entries.
    distroName = "WNIX";
    vendorId = "root-enterprise";
    vendorName = "Root Enterprise";
    variantName = "Ark installer";
    extraOSReleaseArgs = {
      NAME = "wnix";
      PRETTY_NAME = "wnix ${config.system.nixos.release} (${config.system.nixos.codeName})";
      ID_LIKE = "nixos";
    };
  };
  isoImage = {
    volumeID = "wnix-ark-${pkgs.stdenv.hostPlatform.uname.processor}";
    appendToMenuLabel = " Ark Installer";
    efiSplashImage = splash "efi" "#ece2d0" "#8d7137";
    grubTheme = null;
    splashImage = splash "bios" "#111a1e" "#d5b16f";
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
  nixpkgs.overlays = [ (import overlay) ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.registry.wnix.to = { type = "path"; path = toString livePackages; };

  system.build = {
    wnixInstaller = installer;
    wnixLivePackages = livePackages;
    wnixRootPayload = rootPayload;
  };
  environment.systemPackages = [
    installer
    rootPayload
    pkgs.gh
    pkgs.gitMinimal
    pkgs.gnumake
    pkgs.jq
    pkgs.python3
  ];
  environment.etc."root-enterprise".source = rootPayload;
  environment.etc."wnix/configuration".source = installerFiles;
  services.getty.greetingLine = "wnix (doubleunix) · Ark · YHWH";
  services.getty.helpLine = lib.mkAfter ''

    Mount the target under /mnt, then run sudo wnix-install.
    Enter nix shell wnix#yhwh to try the Root Enterprise package set.
  '';
}
