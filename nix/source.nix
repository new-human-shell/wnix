let pin = builtins.fromJSON (builtins.readFile ./pin.json);
in builtins.fetchTarball {
  name = "source";
  url = "https://github.com/NixOS/nixpkgs/archive/${pin.rev}.tar.gz";
  inherit (pin) sha256;
}
