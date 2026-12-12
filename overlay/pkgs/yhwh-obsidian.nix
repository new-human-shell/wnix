{ lib, src, buildNpmPackage, nodejs, makeWrapper, coreutils, xdg-utils }:

buildNpmPackage {
  pname = "yhwh-obsidian";
  version = "0.1.0";
  inherit nodejs src;
  npmDepsHash = "sha256-NvKPYFzQKmJixEPZZeWOXhBL0OrDcwoLU58uQqgLFpY=";

  postPatch = ''
    substituteInPlace lib/universe-seeds.cjs \
      --replace-quiet "https://github.com/thedynamiclinker/lord" "https://github.com/the-third-mountain/lord"
  '';

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    node scripts/cli.mjs export "$out/lib/yhwh-obsidian"
    patchShebangs "$out/lib/yhwh-obsidian/bin"
    makeWrapper "$out/lib/yhwh-obsidian/bin/yhwh-obsidian" "$out/bin/yhwh-obsidian" \
      --prefix PATH : "${lib.makeBinPath [ nodejs coreutils xdg-utils ]}"
    mkdir -p "$out/share/man/man1"
    cp share/man/man1/yhwh-obsidian.1 "$out/share/man/man1/"
    runHook postInstall
  '';

  meta = {
    description = "YHWH Obsidian community plugin installer";
    homepage = "https://github.com/the-third-mountain/yhwh-obsidian";
    mainProgram = "yhwh-obsidian";
  };
}
