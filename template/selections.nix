{ ... }:
{
  wnix = {
    # none, cinnamon, yhwh-cinnamon, plasma, gnome, or xfce
    desktop = "none";
    # Pick attribute names from package-groups.json or use nix search nixpkgs.
    packages = [ ];
    # codex, claude, and yhwh
    gods = [ ];
    # Set public and/or private to an https://github.com/owner/repo URL.
    personal = { };
  };
}
