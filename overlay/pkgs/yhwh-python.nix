{ lib, stdenv, python3Packages, pkg-config, freetype, makeWrapper
, git, gnumake, man, source, yhwh-el }:

let
  build = pname: version: attrs: python3Packages.buildPythonPackage ({
    inherit pname version;
    src = source pname;
    pyproject = true;
    build-system = [ python3Packages.setuptools ];
  } // attrs);

  nativeShaddai = stdenv.mkDerivation {
    pname = "yhwh-shaddai-native";
    version = "0.1.0";
    src = source "yhwh-shaddai";
    nativeBuildInputs = [ pkg-config ];
    buildInputs = [ freetype ];
    buildPhase = ''
      runHook preBuild
      make -C src/yhwh_shaddai/runtime/lib/shdi BUILD="$PWD/build" SHDI_RASTER=1
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 build/workspace "$out/bin/workspace"
      runHook postInstall
    '';
  };

  shaddai = build "yhwh-shaddai" "0.1.0" {
    nativeBuildInputs = [ makeWrapper ];
    postFixup = ''
      for command in "$out"/bin/*; do
        wrapProgram "$command" --set-default YHWH_SHADDAI_NATIVE ${nativeShaddai}/bin/workspace
      done
    '';
    passthru.native = nativeShaddai;
    pythonImportsCheck = [ "yhwh_shaddai" ];
  };

  three = build "yhwh-three" "0.1.0" {
    pythonRemoveDeps = [ "yhwh-el" ];
    nativeBuildInputs = [ makeWrapper ];
    postFixup = ''
      wrapProgram "$out/bin/yhwh-three" --prefix PATH : ${yhwh-el}/bin
    '';
    pythonImportsCheck = [ "yhwh_three" ];
  };
in
{
  yhwh-shaddai = shaddai;
  yhwh-three = three;

  yhwh-baal = build "yhwh-baal" "0.1.0" {
    dependencies = [ shaddai ];
    nativeBuildInputs = [ makeWrapper ];
    postFixup = ''
      for command in "$out"/bin/*; do
        wrapProgram "$command" --set-default YHWH_SHADDAI_NATIVE ${nativeShaddai}/bin/workspace
      done
    '';
    pythonImportsCheck = [ "yhwh_baal" ];
  };

  yhwh = build "yhwh" "0.4.2" {
    pythonRemoveDeps = [ "yhwh-el" ];
    dependencies = [ shaddai three ];
    nativeBuildInputs = [ makeWrapper ];
    postFixup = ''
      for command in "$out"/bin/*; do
        wrapProgram "$command" \
          --suffix PATH : "${lib.makeBinPath [ yhwh-el shaddai three git gnumake man ]}" \
          --suffix MANPATH : "${lib.makeSearchPath "share/man" [ yhwh-el shaddai three man ]}"
      done
    '';
    pythonImportsCheck = [ "yhwh" ];
  };
}
