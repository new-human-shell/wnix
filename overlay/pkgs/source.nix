{ stdenvNoCC, lib, owner, repo, rev, src, homepage }:

stdenvNoCC.mkDerivation {
  pname = "root-source-${owner}-${lib.strings.sanitizeDerivationName repo}";
  version = builtins.substring 0 12 rev;
  inherit src;

  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -d "$out/share/root-repos/${owner}/${repo}"
    cp -a . "$out/share/root-repos/${owner}/${repo}/"
    runHook postInstall
  '';

  meta = {
    description = "Source tree for ${owner}/${repo}";
    inherit homepage;
  };
}
