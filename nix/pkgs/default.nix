# Import upstream payloads as fixed-output Nix sources. No pacman transaction,
# post-install script, host library or mutable package database is involved.
{ pkgs }:
let
  inherit (pkgs) lib;
  pins = builtins.fromJSON (builtins.readFile ./omarchy.json);
  qtApps = [
    "fantasi" "flowtunes" "folio" "hype" "monologue" "omacalc" "omacut"
    "omasnap" "omaview" "omawrite" "plain" "signed"
  ];
  qt = with pkgs.qt6; [ qtbase qtdeclarative qtimageformats qtmultimedia qtsvg qtwayland ];
  gtk = with pkgs; [ glib gtk4 gdk-pixbuf pango graphene ];
  tiny = with pkgs; [ wayland pixman freetype libxkbcommon ];
  python = pkgs.python3.withPackages (p: [ p.pygobject3 p.pycairo ]);
  libs = with pkgs; {
    aether = [ glib webkitgtk_4_1 gtk3 gdk-pixbuf libsoup_3 ];
    disktree-bin = [ libxcb libxkbcommon ];
    folio = [ glib fontconfig zlib wayland libarchive ];
    gliff = gtk ++ [ libadwaita libva libgbm libxkbcommon dbus ];
    hype = [ libwebp zlib ];
    monologue = [ libpulseaudio libjpeg_turbo ];
    omarchy-local-ai = [ python3 ];
    omarchy-screensaver = [ libxkbcommon ];
    omarchy-splashd = tiny ++ [ aquamarine hyprutils libdrm libinput ];
    omarchy-tiny-background = [ wayland ];
    omarchy-tiny-launcher = tiny;
    omarchy-tiny-status = tiny;
    omasnap = [ kdePackages.layer-shell-qt wayland libdeflate ];
    omaview = [ wayland ];
    owe = [ wayland libglvnd libepoxy mpv-unwrapped ffmpeg systemd ];
    playwright-cli = [ nodejs ];
    signed = [ qt6Packages.poppler qpdf ];
    superwhisper-bin = gtk ++ [
      vulkan-loader cairo libxcb fontconfig libxkbcommon fcitx5 gtk4-layer-shell
      libnotify at-spi2-core librsvg python
    ];
    tobi-try = [ ruby ];
    vi = [ ncurses ];
  };

  # Only regular payload files are imported. Rewrite service launchers, symlinks
  # and paths to immutable resources instead of creating /usr on NixOS.
  adapt = {
    folio = ''
      substituteInPlace "$out"/share/dbus-1/services/*.service \
        --replace-fail /usr/bin/folio "$out/bin/folio"
    '';
    omarchy-nvim = ''
      cp -a etc "$out/"
      # omarchy-nvim-setup recreates this link relative to the user's theme.
      rm "$out/etc/skel/.config/nvim/lua/plugins/theme.lua"
      patchShebangs "$out/bin/omarchy-nvim-setup"
      substituteInPlace "$out/bin/omarchy-nvim-setup" \
        --replace-fail '/etc/skel' "$out/etc/skel" \
        --replace-fail /usr/share/omarchy-nvim "$out/share/omarchy-nvim" \
        --replace-fail 'cp -a "$src" "$dest"' 'cp -a "$src" "$dest"; chmod -R u+w "$dest"' \
        --replace-fail 'sudo pacman -S omarchy-nvim' 'wnix update'
    '';
    omarchy-local-ai = ''
      ln -sfn ../share/omarchy-local-ai/omarchy-local-ai "$out/bin/omarchy-local-ai"
      substituteInPlace "$out/share/omarchy-local-ai/agent_local.py" \
        --replace-fail /usr/bin/bash ${pkgs.bash}/bin/bash \
        --replace-fail /usr/bin/python3 ${pkgs.python3}/bin/python3
    '';
    owe = ''
      substituteInPlace "$out/lib/systemd/user/owed.service" \
        --replace-fail /bin/bash ${pkgs.bash}/bin/bash \
        --replace-fail /usr/bin/owed "$out/bin/owed"
    '';
    playwright-cli = ''
      substituteInPlace "$out/bin/playwright-cli" \
        --replace-fail 'exec /usr/lib' "exec ${pkgs.nodejs}/bin/node $out/lib"
    '';
    superwhisper-bin = ''
      cp -a opt "$out/"
      substituteInPlace "$out"/{share/fcitx5/addon/superwhisper.conf,bin/superwhisper} \
        --replace-fail /opt/superwhisper "$out/opt/superwhisper"
      substituteInPlace "$out/lib/systemd/user/superwhisper.service" \
        --replace-fail /usr/bin/superwhisper "$out/bin/superwhisper"
      # User-owned symlinks follow the currently booted system across updates.
      substituteInPlace "$out/share/superwhisper/setup-user" \
        --replace-fail /usr/bin/superwhisper /run/current-system/sw/bin/superwhisper \
        --replace-fail /opt/superwhisper /run/current-system/sw/opt/superwhisper
      substituteInPlace "$out/bin/superwhisper" \
        --replace-fail "through Omarchy's package repository" "through wnix update"
      wrapProgram "$out/bin/superwhisper" \
        --prefix PATH : ${lib.makeBinPath [ python pkgs.libnotify ]} \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ pkgs.gtk4-layer-shell pkgs.libpulseaudio pkgs.wayland ]}
    '';
    tobi-try = ''
      ln -sfn ../lib/tobi-try/try.rb "$out/bin/try"
    '';
  };

  package = name: pin:
    let
      useQt = builtins.elem name qtApps;
      useGtk = builtins.elem name [ "aether" "gliff" "superwhisper-bin" ];
    in pkgs.stdenvNoCC.mkDerivation ({
      pname = name;
      version = lib.replaceStrings [ ":" ] [ "-" ] pin.version;
      src = pkgs.fetchurl {
        url = "https://pkgs.omarchy.org/${pin.channel}/x86_64/${pin.file}";
        name = lib.replaceStrings [ ":" ] [ "-" ] pin.file;
        inherit (pin) sha256;
      };
      nativeBuildInputs = with pkgs; [
        zstd autoPatchelfHook makeWrapper
      ] ++ lib.optional useQt qt6.wrapQtAppsHook
        ++ lib.optionals useGtk [ wrapGAppsHook4 gobject-introspection ];
      buildInputs = [ pkgs.stdenv.cc.cc.lib pkgs.bash ]
        ++ lib.optionals useQt qt ++ (libs.${name} or [ ]);
      dontUnpack = true;
      dontStrip = true;
      dontBuild = true;
      dontConfigure = true;
      installPhase = ''
        runHook preInstall
        tar --zstd -xf "$src" --no-same-owner
        mkdir -p "$out"
        cp -a usr/. "$out/"
        ${adapt.${name} or ""}
        runHook postInstall
      '';
      meta.platforms = [ "x86_64-linux" ];
    } // lib.optionalAttrs (name == "omarchy-nvim") {
      # Leave the plugin cache unchanged, including its internal Git metadata.
      dontPatchShebangs = true;
    });
in
lib.mapAttrs package pins
