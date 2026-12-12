final: prev:

let
  repos = import ./repos.nix;

  source = owner: repo: hash: final.fetchFromGitHub {
    inherit owner repo hash;
    rev = repos.${owner}.${repo};
  };

  repoPackages = final.lib.mapAttrs (owner: repositories:
    final.lib.mapAttrs (repo: rev:
      let remoteRepo =
        if owner == "thedynamiclinker" && repo == "wethenameless.com" then "the-book-of-we.org"
        else repo;
      in final.callPackage ./pkgs/source.nix {
        inherit owner repo rev;
        homepage = "https://github.com/${owner}/${remoteRepo}";
        src =
          if owner == "the-third-mountain" && builtins.hasAttr repo yhwhPins then yhwhSource repo
          else (builtins.fetchTree {
            type = "github";
            inherit owner rev;
            repo = remoteRepo;
          }).outPath;
      }
    ) repositories
  ) repos;

  yhwhPins = import ./yhwh-sources.nix;
  workingSource = import ./yhwh-local.nix { inherit (final) lib; };
  yhwhSource = repo:
    let
      local = workingSource repo;
      embedded = ./. + "/source-cache/${repo}";
      pin = yhwhPins.${repo} or (throw "wnix: no published source pin for ${repo}. Use WNIX_YHWH_SOURCES for local builds.");
    in if builtins.pathExists embedded then embedded
    else if local != null then local
    else final.fetchFromGitHub {
      owner = "the-third-mountain";
      inherit repo;
      inherit (pin) rev hash;
    };

  yhwhPython = final.callPackage ./pkgs/yhwh-python.nix {
    source = yhwhSource;
  };

  tools = final.callPackage ./pkgs/tools.nix {
    inherit source;
  };
in
{
  inherit (tools) grug lord radicalize root-exec root-man vision;
  root-repos = repoPackages;

  inherit (yhwhPython) yhwh yhwh-baal yhwh-shaddai yhwh-three;

  yhwh-el = final.callPackage ./pkgs/yhwh-el.nix {
    src = yhwhSource "yhwh-el";
  };

  yhwh-qde = final.callPackage ./pkgs/yhwh-qde.nix {
    src = let qde = workingSource "yhwh-qde"; in
      if qde != null then qde
      else throw "wnix: set WNIX_YHWH_SOURCES to an authorized yhwh-qde checkout's parent.";
  };

  yhwh-obsidian = final.callPackage ./pkgs/yhwh-obsidian.nix {
    src = yhwhSource "yhwh-obsidian";
  };

  yhwh-sinammon = final.callPackage ./pkgs/yhwh-sinammon.nix {
    src = yhwhSource "yhwh-sinammon";
  };

  yhwh-benammon = final.callPackage ./pkgs/benammon.nix {
    YHWH = final.yhwh-el;
    src = yhwhSource "yhwh-benammon";
  };

  # Old installed configurations can select the modular equivalents.
  YHWH = final.yhwh;
  benammon = final.yhwh-benammon;
  binnamon = final.yhwh-benammon;

  noelf = final.callPackage ./pkgs/noelf.nix {
    src = source "worse-is-better" "noelf"
      "sha256-JrMa5kKPZvzlAsXP4X9eb52VYUNYTIT3BjStPIP3Oog=";
  };

  root-assure = final.python3Packages.buildPythonPackage {
    pname = "assure";
    version = "0.0.6";
    pyproject = true;
    src = source "yhwhs-sacred-landfill" "assure"
      "sha256-2+8swEzpawC/CwuBTSCA0D1SaZ8J3e6iPVCzMJORA6s=";
    build-system = [ final.python3Packages.setuptools ];
    dependencies = [ final.python3Packages.numpy ];
    nativeCheckInputs = [ final.python3Packages.pytestCheckHook ];
    pythonImportsCheck = [ "assure" ];
  };
}
