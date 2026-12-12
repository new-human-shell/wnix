{ lib }:
let
  localWorkspace = builtins.getEnv "WNIX_YHWH_SOURCES";
in repo:
let
  checkout = /. + "${localWorkspace}/${repo}";
  legacy = /. + "${localWorkspace}/yhwh-gtk";
  directory =
    if repo == "yhwh-sinammon" && !builtins.pathExists checkout then legacy
    else checkout;
in if localWorkspace == "" || !builtins.pathExists directory then null else
  lib.cleanSourceWith {
    src = directory;
    filter = path: type:
      lib.cleanSourceFilter path type &&
      !(builtins.elem (baseNameOf path) [ ".gradle" "__pycache__" "build" "dist" "node_modules" "result" "tmp" ]) &&
      !(lib.hasSuffix ".egg-info" (baseNameOf path));
  }
