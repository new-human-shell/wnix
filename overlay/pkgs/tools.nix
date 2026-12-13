{ lib, stdenvNoCC, source, makeWrapper, bash, coreutils, findutils, git
, gnugrep, gnused, gnumake, jq, mpv, python3
}:

{
  root-exec = stdenvNoCC.mkDerivation {
    pname = "root-exec";
    version = "unstable";
    src = source "thedynamiclinker" "exec"
      "sha256-0jXc+iTC5jMN57PSlHHfUIQSXJswaM0FIp2zsd1Q9vs=";

    nativeBuildInputs = [ makeWrapper ];
    buildInputs = [ bash python3 ];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin" "$out/lib/root-exec" "$out/share/bash-completion/completions"
      cp -r bin etc lib share "$out/lib/root-exec/"
      patchShebangs "$out/lib/root-exec/bin"
      for command in "$out/lib/root-exec/bin/"*; do
        [ -x "$command" ] || continue
        name=$(basename -- "$command")
        [ "$name" != grug ] || continue
        makeWrapper "$command" "$out/bin/$name" \
          --prefix PATH : "${lib.makeBinPath [ bash coreutils findutils git gnugrep gnused gnumake python3 ]}"
      done
      for name in gits makes; do
        ln -s "$out/lib/root-exec/lib/bash/completions/$name.sh" "$out/share/bash-completion/completions/$name"
      done
      runHook postInstall
    '';
    meta.mainProgram = "gits";
  };

  lord = stdenvNoCC.mkDerivation {
    pname = "lord";
    version = "unstable";
    src = source "the-third-mountain" "lord"
      "sha256-rRcUOr2NGRgB0IWcsqivnV2vXXMdqcY3whX01mEg11c=";

    postPatch = ''
      substituteInPlace etc/un \
        --replace-quiet "https://github.com/notarealdeveloper/lord" "https://github.com/new-human-shell/lord" \
        --replace-quiet "https://github.com/thedynamiclinker/lord" "https://github.com/new-human-shell/lord" \
        --replace-quiet "https://github.com/the-third-mountain/lord" "https://github.com/new-human-shell/lord" \
        --replace-quiet "https://github.com/thedynamiclinker/yhwh " "https://github.com/yhwhs-sacred-landfill/yhwh-monolith " \
        --replace-quiet "https://github.com/thedynamiclinker/YHWH " "https://github.com/yhwhs-sacred-landfill/yhwh-monolith "

      substituteInPlace lib/bash/completions/yhwh.bash \
        --replace-fail yhwh-sinammon yhwh-gtk
    '';

    nativeBuildInputs = [ makeWrapper ];
    buildInputs = [ bash python3 ];
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin" "$out/lib/lord"
      cp -r bin etc lib src "$out/lib/lord/"
      patchShebangs "$out/lib/lord"
      for command in "$out/lib/lord/bin/"*; do
        [ -x "$command" ] || continue
        name=$(basename -- "$command")
        [ "$name" != nhs ] || continue
        makeWrapper "$command" "$out/bin/$name" \
          --prefix PATH : "${lib.makeBinPath [ bash coreutils findutils git gnugrep gnused jq python3 ]}"
      done
      runHook postInstall
    '';
    meta.mainProgram = "lord";
  };

  grug = stdenvNoCC.mkDerivation {
    pname = "grug";
    version = "unstable";
    src = source "worse-is-better" "grug"
      "sha256-sabesimBNnGfU0VDaihcJx6dzTAeWn0xjLR2N+Kj+Ws=";
    buildInputs = [ bash ];
    dontBuild = true;
    installPhase = ''
      install -Dm755 bin/grug "$out/bin/grug"
    '';
    meta.mainProgram = "grug";
  };

  vision = stdenvNoCC.mkDerivation {
    pname = "vision";
    version = "0.1.0";
    src = source "the-third-mountain" "vision"
      "sha256-fsEL3XB/SQZXJZBNY1t3D4Osmg7BxHmEtrKBH1DVPTI=";
    nativeBuildInputs = [ makeWrapper ];
    buildInputs = [ bash ];
    dontBuild = true;
    installPhase = ''
      install -Dm755 vision "$out/lib/vision/vision"
      install -Dm644 vision.lua "$out/lib/vision/vision.lua"
      makeWrapper "$out/lib/vision/vision" "$out/bin/vision" \
        --prefix PATH : "${lib.makeBinPath [ coreutils mpv ]}"
    '';
    meta.mainProgram = "vision";
  };

  radicalize = stdenvNoCC.mkDerivation {
    pname = "radicalize";
    version = "unstable";
    src = source "yhwhs-sacred-landfill" "radicalize"
      "sha256-hApgewa0h8pVD2txeTbkcJ/chPc+QETEKSn9AY16bxE=";
    nativeBuildInputs = [ makeWrapper ];
    buildInputs = [ bash ];
    dontBuild = true;
    installPhase = ''
      install -Dm755 radicalize "$out/lib/radicalize/radicalize"
      install -Dm644 radicalize.jsonl "$out/share/radicalize/radicalize.jsonl"
      substituteInPlace "$out/lib/radicalize/radicalize" \
        --replace-fail '"radicalize.jsonl"' "$out/share/radicalize/radicalize.jsonl"
      makeWrapper "$out/lib/radicalize/radicalize" "$out/bin/radicalize" \
        --prefix PATH : "${lib.makeBinPath [ coreutils gnugrep gnused jq ]}"
    '';
    meta.mainProgram = "radicalize";
  };

  root-man = stdenvNoCC.mkDerivation {
    pname = "root-man";
    version = "unstable";
    src = source "yhwhs-sacred-landfill" "man"
      "sha256-WgFQVeM66/7ednr7uspi863O9GVSCjg3tXOFwOllpIQ=";
    dontBuild = true;
    installPhase = ''
      install -Dm644 -t "$out/share/man/man1" man1/*.1
    '';
    meta = {
      description = "Root Enterprise manual pages";
      priority = 10;
    };
  };
}
