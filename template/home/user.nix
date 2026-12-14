#####################
### home/user.nix ###
#####################

{ config, lib, osConfig, pkgs, ... }:

let
  seedRoot = pkgs.writeShellApplication {
    name = "wnix-seed-root-shell";
    runtimeInputs = [ pkgs.coreutils pkgs.diffutils ];
    text = ''
      root="$1/root"
      rc="$root/etc/bashrc"
      if [[ -f "$rc" && -r "$rc" ]]; then exit 0; fi

      staging=$(mktemp -d -- "$1/.wnix-root.XXXXXXXX")
      trap 'rm -rf -- "$staging"' EXIT
      cp -R -- ${./root-shell}/. "$staging/"
      chmod -R u+rwX -- "$staging"

      if [[ ! -e "$root" && ! -L "$root" ]]; then
        mv -T --no-clobber -- "$staging" "$root"
      elif [[ -d "$root" && ! -L "$root" && ! -e "$rc" && ! -L "$rc" ]]; then
        for dir in etc lib lib/bash; do
          if [[ -L "$root/$dir" || ( -e "$root/$dir" && ! -d "$root/$dir" ) ]]; then
            printf '%s\n' "Cannot install the Bash starter into $root/$dir." >&2
            exit 1
          fi
        done
        for file in lib/bash/{import,path}.sh; do
          if [[ -e "$root/$file" || -L "$root/$file" ]] && ! cmp -s -- "$staging/$file" "$root/$file"; then
            printf '%s\n' "Add your own Bash startup at $rc to use the existing $root/$file." >&2
            exit 1
          fi
        done
        mkdir -p -- "$root/etc" "$root/lib/bash"
        for file in lib/bash/{import,path}.sh etc/bashrc; do
          mv -T --no-clobber -- "$staging/$file" "$root/$file"
        done
      fi
      if [[ ! -f "$rc" || ! -r "$rc" ]]; then
        printf '%s\n' "Expected a readable Bash startup at $rc." >&2
        exit 1
      fi
    '';
  };
in

{
  news.display = "silent";

  # ~/.config/git
  programs.git = {
    enable = true;
    settings = {
      # user.name = "User";
      # user.email = "";
      init.defaultBranch = "master";
      pull.rebase = true;
    };
  };

  # ~/.config/gh
  # programs.gh = {
  #   enable = true;
  #   gitCredentialHelper.enable = true;
  # };

  dconf.settings."org/cinnamon/desktop/background" = lib.mkIf
    (osConfig.wnix.desktop == "cinnamon") {
      picture-uri = "file://${../etc/wallpapers/sinai.png}";
      picture-options = "zoom";
    };

  programs.bash.enable = true;
  home.file.".bashrc".source = lib.mkForce (
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/root/etc/bashrc"
  );
  home.activation.seedRootShell = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
    run ${lib.getExe seedRoot} ${lib.escapeShellArg config.home.homeDirectory}
  '';

  # Don't delete this
  home.stateVersion = "27.05";
  systemd.user.startServices = "suggest";
}
