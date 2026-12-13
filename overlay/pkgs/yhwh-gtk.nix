{ lib, stdenvNoCC, src, makeWrapper, cjs, nodejs, coreutils, gtk3
, libsoup_3, webkitgtk_4_1, gst_all_1, yhwh-el }:
let
  gi = lib.makeSearchPath "lib/girepository-1.0" [ gtk3 libsoup_3 webkitgtk_4_1 ];
  gst = lib.makeSearchPath "lib/gstreamer-1.0" (with gst_all_1; [
    gst-plugins-base gst-plugins-good gst-plugins-bad gst-plugins-ugly gst-libav
  ]);
in stdenvNoCC.mkDerivation {
  pname = "yhwh-gtk";
  version = "0.1.0";
  inherit src;
  nativeBuildInputs = [ makeWrapper nodejs ];
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    runtime="$out/lib/yhwh-gtk"
    mkdir -p "$runtime/src" "$runtime/bin"
    cp -R src/tools src/yhwh-gtk "$runtime/src/"
    install -Dm755 bin/yhwh-gtk "$runtime/bin/yhwh-gtk"
    cp -R share "$out/share"
    patchShebangs "$runtime/bin"
    makeWrapper "$runtime/bin/yhwh-gtk" "$out/bin/yhwh-gtk" \
      --set-default SINAMMON_CJS "${cjs}/bin/cjs" \
      --set-default YHWH_EL_SOURCE "${yhwh-el}/lib/yhwh-el" \
      --prefix PATH : "${lib.makeBinPath [ nodejs coreutils yhwh-el ]}" \
      --prefix GI_TYPELIB_PATH : "${gi}" \
      --prefix GST_PLUGIN_PATH_1_0 : "${gst}"
    runHook postInstall
  '';

  meta = {
    description = "YHWH GTK workspace";
    homepage = "https://github.com/new-human-shell/yhwh-gtk";
    mainProgram = "yhwh-gtk";
    platforms = lib.platforms.linux;
  };
}
