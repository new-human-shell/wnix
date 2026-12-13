{ lib, src, buildNpmPackage, fetchNpmDeps, makeWrapper, bash, coreutils
, electron, file, git, nodejs, pkg-config, python3, xdg-utils }:

buildNpmPackage (finalAttrs: {
  pname = "yhwh-el";
  version = "0.1.2";
  inherit src nodejs;
  npmRoot = "src";

  npmDeps = fetchNpmDeps {
    inherit src;
    name = "${finalAttrs.pname}-${finalAttrs.version}-npm-deps";
    postPatch = "cd src";
    hash = "sha256-jsmS/8W3Dc74FN9FIuP52dtzA+luYwBnzBMjOcVtZiQ=";
  };

  env.ELECTRON_SKIP_BINARY_DOWNLOAD = "1";

  postPatch = ''
    substituteInPlace src/lib/universe-seeds.cjs \
      --replace-quiet "https://github.com/thedynamiclinker/lord" "https://github.com/new-human-shell/lord" \
      --replace-quiet "https://github.com/the-third-mountain/lord" "https://github.com/new-human-shell/lord"
  '';

  nativeBuildInputs = [ makeWrapper pkg-config ];
  buildInputs = [ bash python3 ];

  buildPhase = ''
    runHook preBuild
    node src/tools/default/build.cjs
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    python3 scripts/install.py install "$out"
    patchShebangs "$out/lib/yhwh-el/bin" "$out/lib/yhwh-el/lib" "$out/lib/yhwh-el/src/tools"
    for command in "$out"/bin/*; do
      wrapProgram "$command" \
        --set-default YHWH_NODE "${nodejs}/bin/node" \
        --set-default YHWH_ELECTRON "${electron}/bin/electron" \
        --prefix PATH : "${lib.makeBinPath [ bash coreutils file git nodejs python3 xdg-utils ]}"
    done
    mkdir -p "$out/share/applications" "$out/share/icons"
    ln -s "$out/lib/yhwh-el/share/icons/hicolor" "$out/share/icons/hicolor"
    substitute share/applications/yhwh.desktop "$out/share/applications/yhwh.desktop" \
      --replace-fail '@EXEC@' "$out/bin/yhwh-el --desktop-launch" \
      --replace-fail '@NODE@' "$out/bin/yhwh-el" \
      --replace-fail '@ICON@' yhwh
    runHook postInstall
  '';

  meta = {
    description = "YHWH Electron workspace";
    homepage = "https://github.com/new-human-shell/yhwh-el";
    mainProgram = "yhwh-el";
    platforms = lib.platforms.linux;
  };
})
