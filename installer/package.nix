{
  lib,
  callPackage,
  stdenv,
  path,
  runCommand,
  writeShellApplication,
  writeText,
  python3,
  coreutils,
  gitMinimal,
  util-linux,
  nix,
  nixos-install,
  nixos-enter,
  nano,
  cacert,
  gnugrep,
  gnused,
  systemd,
  kbd,
  btrfs-progs,
  cryptsetup,
  dosfstools,
  e2fsprogs,
  f2fs-tools,
  gptfdisk,
  lvm2,
  mtools,
  ntfs3g,
  parted,
  xfsprogs,
  calamares,
  calamares-nixos-extensions,
  graphical ? true,
  liveMedia ? false,
}:

let
  icon = callPackage ./icon.nix { };
  logo = callPackage ./logo.nix { };
  source = lib.cleanSource ./.;
  nixpkgs = lib.cleanSource path;
  release = lib.trivial.release;
  tools = (import (path + "/nixos/lib/eval-config.nix") {
    system = stdenv.hostPlatform.system;
    modules = [ ];
  }).config.system.build;

  support = runCommand "ark-support" { } ''
    mkdir -p "$out"
    cp ${./calamares/host_storage.py} "$out/host_storage.py"
    substitute ${./ark_support.py} "$out/ark_support.py" \
      --replace-fail @source@ ${source} \
      --replace-fail @git@ ${lib.getExe gitMinimal}
  '';

  terminal = writeShellApplication {
    name = "wnix-install";
    runtimeInputs = [
      coreutils gitMinimal gnugrep gnused nano nix nixos-enter nixos-install
      python3 tools.nixos-generate-config util-linux
    ];
    text = ''
      export SSL_CERT_FILE="''${SSL_CERT_FILE:-${cacert}/etc/ssl/certs/ca-bundle.crt}"
      export WNIX_SUPPORT=${support}/ark_support.py
      export WNIX_NIXPKGS=${nixpkgs}
      export WNIX_NIXOS_RELEASE=${release}
    '' + builtins.readFile ./install.sh;
  };

  arkCalamares = calamares.overrideAttrs (old: {
    patches = old.patches ++ [ ./calamares/host-partitions.patch ];
  });

  extensions = calamares-nixos-extensions.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ python3 ];
    postInstall = (old.postInstall or "") + ''
      settings="$out/etc/calamares"
      branding="$out/share/calamares/branding/nixos"
      module="$out/lib/calamares/modules/nixos/main.py"

      python3 ${./calamares/patch.py} "$out"
      substituteInPlace "$module" \
        --replace-fail @support@ ${support} \
        --replace-fail @nixpkgs@ ${nixpkgs} \
        --replace-fail @release@ ${release} \
        --replace-fail @modelMap@ ${systemd}/share/systemd/kbd-model-map

      cp ${./calamares/repository.conf} "$settings/modules/repository.conf"
      cp ${./calamares/preflight.conf} "$settings/modules/preflight.conf"
      cp ${./calamares/checkout.conf} "$settings/modules/checkout.conf"
      ${lib.optionalString (!liveMedia) ''
        # Keep volume group management on the bootable installer.
        printf '\nlvm: { enable: false }\n' >> "$settings/modules/partition.conf"
      ''}
      cp ${./calamares/repository.qml} "$branding/notesqml@repository.qml"
      cp ${logo} "$branding/ark.png"
      cp ${./wnix-installer.svg} "$branding/wnix-installer.svg"
    '';
  });

  graphicalLauncher = writeShellApplication {
    name = "ark-calamares";
    runtimeInputs = [
      btrfs-progs coreutils cryptsetup dosfstools e2fsprogs f2fs-tools gnugrep gnused
      gptfdisk kbd lvm2 mtools nix nixos-enter nixos-install ntfs3g parted systemd
      tools.nixos-generate-config util-linux xfsprogs
    ];
    text = ''
      export SSL_CERT_FILE="''${SSL_CERT_FILE:-${cacert}/etc/ssl/certs/ca-bundle.crt}"
      export NIX_PATH=nixpkgs=${nixpkgs}
      export XDG_CONFIG_DIRS=${extensions}/etc
      export XDG_DATA_DIRS=${extensions}/share:"''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
      export QT_QPA_PLATFORM="''${QT_QPA_PLATFORM:-xcb}"

      exec 9>/run/lock/wnix-install.lock
      flock -n 9 || { printf '%s\n' 'Another Ark session is open.' >&2; exit 1; }
      cd /
      ${if liveMedia then ''
        unset WNIX_HOST_STORAGE
      '' else ''
        WNIX_HOST_STORAGE=$(${lib.getExe python3} ${support}/host_storage.py)
        export WNIX_HOST_STORAGE
      ''}
      exec ${lib.getExe arkCalamares} --xdg-config "$@"
    '';
  };

  launcher = writeShellApplication {
    name = "wnix-ark";
    text = ''
      case "''${1:-}" in
        --help|-h)
          printf '%s\n' 'Usage: wnix-ark [--terminal [OPTIONS]]' \
            'Open the Wnix installer. Run wnix-install --help for terminal options.'
          exit 0
          ;;
        --terminal)
          shift
          ;;
        *)
          ${lib.optionalString graphical ''
            if (( EUID == 0 )); then
              exec ${lib.getExe graphicalLauncher} "$@"
            fi
            exec pkexec ${lib.getExe graphicalLauncher} "$@"
          ''}
          ;;
      esac
      if (( EUID == 0 )) || [[ "''${1:-}" == --help || "''${1:-}" == -h ]]; then
        exec ${lib.getExe terminal} "$@"
      fi
      exec sudo ${lib.getExe terminal} "$@"
    '';
  };

  policy = writeText "org.wnix.ark.policy" ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
      "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <action id="org.wnix.ark">
        <description>Run the Wnix installer</description>
        <message>Authentication is required to run the Wnix installer</message>
        <defaults>
          <allow_any>auth_admin</allow_any>
          <allow_inactive>auth_admin</allow_inactive>
          <allow_active>auth_admin</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">${lib.getExe graphicalLauncher}</annotate>
        <annotate key="org.freedesktop.policykit.exec.allow_gui">true</annotate>
      </action>
    </policyconfig>
  '';
in
runCommand "wnix" {
  meta = {
    description = "Ark installer for Wnix";
    mainProgram = "wnix-ark";
    platforms = lib.platforms.linux;
  };
} ''
  install -d "$out/bin"
  ln -s ${lib.getExe launcher} "$out/bin/wnix-ark"
  ln -s ${lib.getExe terminal} "$out/bin/wnix-install"
  install -Dm644 ${./wnix-installer.desktop} "$out/share/applications/wnix-installer.desktop"
  cp -R ${icon}/share/icons "$out/share/"
  ${if graphical then ''
    install -Dm644 ${policy} "$out/share/polkit-1/actions/org.wnix.ark.policy"
  '' else ''
    substituteInPlace "$out/share/applications/wnix-installer.desktop" \
      --replace-fail Terminal=false Terminal=true
  ''}
''
