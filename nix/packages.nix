# The x86 manifest is owned by the fork. Keep its order and the first occurrence,
# like omarchy-pkg-defaults, so new packages need only be added in one place.
{ pkgs, extra ? { } }:
let
  inherit (pkgs) lib;
  manifest = builtins.readFile ../omarchy/install/omarchy-base.packages;
  strip = line: lib.trim (builtins.head (lib.splitString "#" line));
  defaults = lib.unique (lib.filter (n: n != "") (map strip (lib.splitString "\n" manifest)));

  # Arch-only package operations and firewall setup have system-level owners.
  replaced = {
    expac = "Nix package inventory";
    kernel-modules-hook = "NixOS kernel generations";
    omarchy-boot-secure = "Arch boot integration, not applicable to the NixOS bootloader";
    pacman-contrib = "Nix updates and garbage collection";
    ufw = "NixOS firewall";
    ufw-docker = "NixOS firewall and Docker networking";
    yay = "Nix package installation";
  };

  # Native Nixpkgs names take precedence only after these known renames.
  # Never install pkgs.folio (the GNOME notes app) as Omarchy's file manager.
  renamed = with pkgs; {
    adwaita-cursors = adwaita-icon-theme;
    base-devel = symlinkJoin {
      name = "base-devel";
      paths = [
        autoconf automake binutils bison fakeroot file findutils flex gawk gcc
        gettext gnugrep groff gzip libtool m4 gnumake patch pkg-config texinfo which
      ];
    };
    bluez-utils = bluez;
    fcitx5-chinese-addons = qt6Packages.fcitx5-chinese-addons;
    fcitx5-qt = qt6Packages.fcitx5-qt;
    gvfs-mtp = gvfs;
    gvfs-nfs = gvfs;
    gvfs-smb = gvfs;
    libvips = vips;
    libreoffice-fresh = libreoffice;
    lua51 = lua5_1;
    maplemono-nf-cn-basic = maple-mono.NF-CN;
    mariadb-libs = mariadb-connector-c;
    mise-bin = mise;
    noto-fonts-cjk-vf = noto-fonts-cjk-sans;
    noto-fonts-emoji = noto-fonts-color-emoji;
    nss-mdns = nssmdns;
    nvim = neovim;
    omarchy-hyprland-titlebars = callPackage ./pkgs/titlebars.nix { };
    # Omarchy's patches add drivers for ARM laptops. This image targets x86.
    omarchy-power-profiles-daemon = power-profiles-daemon;
    postgresql-libs = libpq;
    python-gobject = python3Packages.pygobject3;
    python-poetry-core = python3Packages.poetry-core;
    qemu-user-static-binfmt = qemu-user;
    terminus-font = terminus_font;
    tesseract-data-eng = tesseract;
    tree-sitter-cli = tree-sitter;
    ttf-jetbrains-mono-nerd-basic = nerd-fonts.jetbrains-mono;
    "wlroots0.20" = wlroots_0_20;
    woff2-font-awesome = font-awesome;
    xorg-xrandr = xrandr;
  };

  upstream = import ./pkgs { inherit pkgs; };
  resolve = name:
    if extra ? ${name} then extra.${name}
    else if upstream ? ${name} then upstream.${name}
    else if renamed ? ${name} then renamed.${name}
    else if lib.hasPrefix "qt6-" name then pkgs.qt6.${"qt" + lib.removePrefix "qt6-" name} or null
    else pkgs.${name} or null;

  # These two are dependencies of the main omarchy package itself.
  required = defaults ++ [ "omarchy-themes-backgrounds" "omarchy-speedtest" ];
  requested = lib.filter (name: !(replaced ? ${name})) required;
  byName = lib.filterAttrs (_: lib.isDerivation) (lib.genAttrs requested resolve);
  missing = lib.filter (name: !(byName ? ${name})) requested;
in {
  inherit defaults byName missing replaced;
  packages = lib.unique (map (name: byName.${name}) (lib.filter (name: byName ? ${name}) requested));
}
