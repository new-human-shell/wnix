{ nixpkgs ? ./src/nixpkgs, system ? builtins.currentSystem }:

let
  pkgs = import nixpkgs { inherit system; };
in
{
  wnix = pkgs.callPackage ./installer/package.nix { };
  installerIcon = pkgs.callPackage ./installer/icon.nix { };
}
