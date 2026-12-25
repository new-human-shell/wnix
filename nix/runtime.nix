{ lib, stdenvNoCC, bash, perl, python3, coreutils }:
stdenvNoCC.mkDerivation {
  pname = "wnix-desktop";
  version = "1";
  src = lib.fileset.toSource {
    root = ../omarchy;
    fileset = lib.fileset.unions (map (name: ../omarchy + "/${name}") [
      "applications" "icon.png" "logo.svg" "logo.txt" "icon.txt" "bin" "config" "default" "etc" "icons" "install"
      "migrations" "shell" "themes" "version" "LICENSE"
    ]);
  };
  dontBuild = true;
  installPhase = ''
    runtime="$out/share/omarchy"
    mkdir -p "$runtime" "$out/bin" "$out/share/fonts/truetype" "$out/lib/systemd/user"
    cp -r . "$runtime/"
    cp ${./Logo.qml} "$runtime/default/splash/ui/Logo.qml"
    cp ${./session} "$runtime/default/splash/login-session"
    cp ${./wnix-pkg} "$runtime/bin/wnix-pkg"
    chmod +x "$runtime/default/splash/login-session" "$runtime/bin/wnix-pkg"
    for command in "$runtime"/bin/*; do
      ln -s "$command" "$out/bin/''${command##*/}"
    done
    ln -s omarchy "$out/bin/wnix"
    cp default/fonts/omarchy/omarchy.ttf "$out/share/fonts/truetype/"
    cp -r etc/systemd/user/. default/systemd/user/. "$out/lib/systemd/user/"
    for icon in applications/icons/*; do
      case "$icon" in
        *.svg) size=scalable ;;
        *.png) size=256x256 ;;
        *) continue ;;
      esac
      install -Dm644 "$icon" "$out/share/icons/hicolor/$size/apps/''${icon##*/}"
    done
    # Follow the running system generation for Arch's absolute executable paths.
    find "$runtime" "$out/lib/systemd" -type f -print0 | xargs -0 grep -IlZ -e '/usr/bin/' -e '/bin/bash' -e '/usr/lib/omarchy' |
      xargs -0 sed -i -e 's@/usr/bin/sudo\b@/run/wrappers/bin/sudo@g' \
        -e 's@/usr/bin/pkexec\b@/run/wrappers/bin/pkexec@g' \
        -e 's@/usr/bin/@/run/current-system/sw/bin/@g' \
        -e 's@/usr/lib/omarchy@/run/current-system/sw/lib/omarchy@g' \
        -e 's@^#!/bin/bash@#!${bash}/bin/bash@' \
        -e 's@^#!/run/current-system/sw/bin/python3@#!${python3}/bin/python3@' \
        -e 's@^#!/run/current-system/sw/bin/perl@#!${perl}/bin/perl@' \
        -e 's@^#!/run/current-system/sw/bin/env @#!${coreutils}/bin/env @'
  '';
  dontPatchShebangs = true;
}
