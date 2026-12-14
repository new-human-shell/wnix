{ config, lib, pkgs, ... }:

let
  inherit (lib) mkIf mkMerge mkOption types;
  cfg = config.wnix;
  cinnamon = builtins.elem cfg.desktop [ "cinnamon" "yhwh-cinnamon" ];
  graphical = cfg.desktop != "none";

  pythonFoundry = python: python.withPackages (ps: with ps; [
    pip build pytest setuptools cython twine ipython sly curio
    requests beautifulsoup4 selenium yt-dlp numpy sympy editdistance
    scipy pandas matplotlib pycairo pyqt6 seaborn scikit-learn h5py pillow lz4
    google-auth-oauthlib google-api-python-client geoip2
  ]);

  recipes = {
    root-assure-env = pkgs.python3.withPackages (_: [ pkgs.root-assure ]);
    python314-foundry = lib.hiPrio (pythonFoundry pkgs.python314);
    python314-free-threaded-foundry = pythonFoundry pkgs.python314FreeThreading;
    weatherspect-perl-env = pkgs.perl.withPackages (ps: with ps; [ TermAnimation JSON LWP ]);
  };

  getPackage = name:
    recipes.${name} or (lib.attrByPath (lib.splitString "." name)
      (throw "wnix: package ${name} is unavailable in this Nixpkgs.") pkgs);

  fontNames = [
    "noto-fonts" "noto-fonts-cjk-sans" "noto-fonts-cjk-serif" "noto-fonts-color-emoji"
    "source-han-serif" "culmus" "unifont" "google-fonts" "wqy_zenhei"
    "arphic-ukai" "arphic-uming" "babelstone-han" "dejavu_fonts" "liberation_ttf"
  ];

  personalRepos = lib.unique (lib.filter (url: url != null) [ cfg.personal.public cfg.personal.private ]);
  githubURL = types.nullOr (types.strMatching "https://github[.]com/[a-zA-Z0-9][a-zA-Z0-9-]*/[a-zA-Z0-9_.-]*[a-zA-Z0-9_-][a-zA-Z0-9_.-]*");
  getPersonal = pkgs.writeShellApplication {
    name = "wnix-get-personal";
    runtimeInputs = [ pkgs.coreutils pkgs.git ];
    text = ''
      result=0
      for url in ${lib.escapeShellArgs personalRepos}; do
        path=''${url#https://github.com/}
        destination="$HOME/src/$path"
        if [[ -e "$destination" || -L "$destination" ]]; then
          printf 'Already exists: %s\n' "$destination"
        else
          mkdir -p -- "''${destination%/*}"
          git clone -- "$url" "$destination" || result=1
        fi
        if [[ -d "$destination" ]]; then
          shortcut="$HOME/src/''${path##*/}"
          if [[ ! -e "$shortcut" && ! -L "$shortcut" ]]; then
            ln -sT -- "$path" "$shortcut" || result=1
          elif [[ ! "$shortcut" -ef "$destination" ]]; then
            printf 'Shell shortcut already in use: %s\n' "$shortcut" >&2
          fi
        fi
      done
      exit "$result"
    '';
  };
in
{
  options.wnix = {
    desktop = mkOption {
      type = types.enum [ "none" "cinnamon" "yhwh-cinnamon" "plasma" "gnome" "xfce" ];
      default = "none";
      description = "Desktop session and corresponding login manager.";
    };
    packages = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Nixpkgs or Root Enterprise package attribute paths.";
    };
    gods = mkOption {
      type = types.listOf (types.enum [ "codex" "claude" "yhwh" ]);
      default = [ ];
      description = "Optional residents of the machine.";
    };
    personal = {
      public = mkOption {
        type = githubURL;
        default = null;
        description = "Public GitHub repository to retrieve with wnix-get-personal.";
      };
      private = mkOption {
        type = githubURL;
        default = null;
        description = "Private GitHub repository to retrieve with wnix-get-personal.";
      };
    };
  };

  config = mkMerge [
    {
      environment.systemPackages =
        (map getPackage (lib.unique cfg.packages))
        ++ lib.optional (builtins.elem "codex" cfg.gods) pkgs.codex
        ++ lib.optional (builtins.elem "claude" cfg.gods) pkgs.claude-code
        ++ lib.optional (builtins.elem "yhwh" cfg.gods) pkgs.yhwh
        ++ lib.optional (personalRepos != [ ]) getPersonal;
      fonts.packages = map getPackage (lib.intersectLists fontNames cfg.packages);
    }
    (mkIf graphical {
      hardware.graphics.enable = true;
      security.polkit.enable = true;
      security.rtkit.enable = true;
      services.pipewire = { enable = true; pulse.enable = true; alsa.enable = true; };
      services.xserver.enable = true;
    })
    (mkIf (cinnamon || cfg.desktop == "xfce") {
      services.xserver.displayManager.lightdm = {
        enable = true;
        greeters.gtk.enable = true;
        greeters.slick.enable = false;
      };
    })
    (mkIf cinnamon {
      services.xserver.desktopManager.cinnamon.enable = true;
      services.displayManager.defaultSession = lib.mkDefault
        cfg.desktop;
    })
    (mkIf (cfg.desktop == "yhwh-cinnamon") {
      services.displayManager.sessionPackages = [ pkgs.yhwh-cinnamon ];
    })
    (mkIf (cfg.desktop == "plasma") {
      services.desktopManager.plasma6.enable = true;
      services.displayManager.sddm = { enable = true; wayland.enable = true; };
    })
    (mkIf (cfg.desktop == "gnome") {
      services.desktopManager.gnome.enable = true;
      services.displayManager.gdm.enable = true;
    })
    (mkIf (cfg.desktop == "xfce") {
      services.xserver.desktopManager.xfce.enable = true;
    })
  ];
}
