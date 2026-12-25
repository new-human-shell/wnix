{ nixpkgsSource ? import ./nix/source.nix }:
let
  lib = import (nixpkgsSource + "/lib");
  evaluate = modules: specialArgs: import (nixpkgsSource + "/nixos/lib/eval-config.nix") {
    inherit modules specialArgs;
    system = "x86_64-linux";
  };
  # Never copy the working directory wholesale.
  source = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./configuration.nix ./default.nix ./nix ./omarchy ./installer
      ./Makefile ./README.md ./AGENTS.md
    ];
  };
  target = evaluate [ ./configuration.nix ] {};
  live = evaluate [ ./nix/system.nix ./nix/iso.nix ] {
    inherit source nixpkgsSource;
    live = true;
    targetSystem = target.config.system.build.toplevel;
  };
  pkgs = target.pkgs;
in {
  inherit source;
  runtime = pkgs.callPackage ./nix/runtime.nix {};
  packages = import ./nix/packages.nix { inherit pkgs; };
  system = target.config.system.build.toplevel;
  iso = live.config.system.build.isoImage;
  liveSystem = live.config.system.build.toplevel;
}
