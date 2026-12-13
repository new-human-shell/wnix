{ lib, runCommand, src, YHWH, bash, makeWrapper, cinnamon, cinnamon-session
, cinnamon-settings-daemon, muffin, nemo, gnome-keyring, at-spi2-core
, cjs, electron, gtk3, libsoup_3, nodejs, webkitgtk_4_1, xapp, xdg-user-dirs
, xprop, gst_all_1, yhwh-gtk
}:

let
  benammonMuffin = muffin.overrideAttrs (old: {
    patches = old.patches ++ [ ./benammon/muffin.patch ];
  });
  benammonNemo = nemo.overrideAttrs (old: {
    patches = old.patches ++ [ ./benammon/nemo.patch ];
  });
  runtime = cinnamon.override { muffin = benammonMuffin; nemo = benammonNemo; };
  plugins = lib.makeSearchPath "lib/gstreamer-1.0" [
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
  ];
in
assert lib.assertMsg (runtime.version == "6.6.9")
  "Benammon is based on Cinnamon 6.6.9 and needs the matching runtime.";

runCommand "benammon-${runtime.version}" {
  nativeBuildInputs = [ bash makeWrapper ];
  passthru.providedSessions = [ "binnamon-session" ];
  meta = {
    description = "Cinnamon desktop with the YHWH workspace";
    homepage = "https://github.com/new-human-shell/yhwh-benammon";
    mainProgram = "binnamon-session";
    platforms = lib.platforms.linux;
  };
} ''
  mkdir -p "$out/bin" "$out/share/xsessions" "$out/share/cinnamon-session/sessions" \
    "$out/share/binnamon" "$out/etc/xdg/autostart" "$out/lib"
  cp -r --no-preserve=mode ${src}/js "$out/share/binnamon/js"
  ln -s ${runtime}/share/cinnamon/js/misc/config.js "$out/share/binnamon/js/misc/config.js"
  cp -r --no-preserve=mode ${src}/binnamon "$out/lib/binnamon"
  chmod +x "$out/lib/binnamon/yhwh" "$out/lib/binnamon/yhwh-electron"
  patchShebangs "$out/lib/binnamon"
  makeWrapper "$out/lib/binnamon/yhwh" "$out/bin/binnamon-yhwh" \
    --set-default BINNAMON_YHWH_CHECKOUT "${YHWH}/lib/yhwh-el" \
    --set-default YHWH_NODE "${nodejs}/bin/node" \
    --set-default YHWH_ELECTRON "${electron}/bin/electron" \
    --set-default SINAMMON_CJS "${cjs}/bin/cjs" \
    --prefix GI_TYPELIB_PATH : "${lib.makeSearchPath "lib/girepository-1.0" [ gtk3 libsoup_3 webkitgtk_4_1 ]}"

  settings=${runtime}/share/cinnamon/cinnamon-settings
  binnamonSettings="$out/share/binnamon/cinnamon-settings"
  settingsLauncher="$out/lib/binnamon/bin/cinnamon-settings"
  mkdir -p "$(dirname "$settingsLauncher")"
  cp -rs --no-preserve=mode "$settings" "$binnamonSettings"
  unlink "$binnamonSettings/cinnamon-settings.py"
  substitute ${src}/files/usr/share/cinnamon/cinnamon-settings/cinnamon-settings.py \
    "$binnamonSettings/cinnamon-settings.py" \
      --replace-fail '#!/usr/bin/python3' "$(head -n1 "$settings/cinnamon-settings.py")" \
      --replace-fail '/usr/share/locale' '/run/current-system/sw/share/locale'
  substitute ${runtime}/bin/cinnamon-settings "$settingsLauncher" \
    --replace-fail "${runtime}/bin/.cinnamon-settings-wrapped" "$binnamonSettings/cinnamon-settings.py"
  chmod +x "$settingsLauncher" "$binnamonSettings/cinnamon-settings.py"
  wrapProgram "$settingsLauncher" --set BINNAMON_SESSION 1

  for entry in ${cinnamon-settings-daemon}/etc/xdg/autostart/*.desktop \
    ${at-spi2-core}/etc/xdg/autostart/at-spi-dbus-bus.desktop \
    ${gnome-keyring}/etc/xdg/autostart/gnome-keyring-*.desktop \
    ${xapp}/etc/xdg/autostart/xapp-sn-watcher.desktop \
    ${xdg-user-dirs}/etc/xdg/autostart/xdg-user-dirs.desktop; do
    if [ -f "$entry" ]; then ln -s "$entry" "$out/etc/xdg/autostart/"; fi
  done
  substitute ${src}/binnamon/session/binnamon.session "$out/share/cinnamon-session/sessions/binnamon.session" \
    --replace-fail 'Name=Binnamon' 'Name=Benammon'
  substitute ${src}/binnamon/session/binnamon.desktop "$out/share/xsessions/binnamon-session.desktop" \
    --replace-fail 'Name=Binnamon' 'Name=Benammon' \
    --replace-fail '@session@' "$out/bin/binnamon-session"
  echo 'X-LightDM-DesktopName=X-Cinnamon' >> "$out/share/xsessions/binnamon-session.desktop"

  install -Dm755 ${src}/bin/yhwh-benammon "$out/lib/binnamon/bin/yhwh-benammon"
  install -Dm644 ${src}/share/man/man1/yhwh-benammon.1 "$out/share/man/man1/yhwh-benammon.1"
  patchShebangs "$out/lib/binnamon/bin/yhwh-benammon"
  makeWrapper "$out/lib/binnamon/bin/yhwh-benammon" "$out/bin/yhwh-benammon" \
    --prefix PATH : "$out/bin:${yhwh-gtk}/bin"

  makeWrapper ${cinnamon-session}/bin/cinnamon-session "$out/bin/binnamon-session" \
    --add-flags "--session=binnamon --autostart=$out/etc/xdg/autostart" \
    --set BINNAMON_SESSION 1 \
    --set BINNAMON_NEMO_DESKTOP "${benammonNemo}/bin/nemo-desktop" \
    --set BINNAMON_SCREEN_RECORDER 1 \
    --set CINNAMON_JS "$out/share/binnamon/js" \
    --set DCONF_PROFILE binnamon \
    --set XDG_CURRENT_DESKTOP X-Cinnamon \
    --set XDG_SESSION_DESKTOP binnamon \
    --prefix GST_PLUGIN_PATH_1_0 : "${plugins}" \
    --prefix PATH : "$out/lib/binnamon/bin:$out/bin:${runtime}/bin:${benammonNemo}/bin:${xprop}/bin:${YHWH}/bin" \
    --prefix XDG_DATA_DIRS : "$out/share:${runtime}/share:${benammonNemo}/share"
''
