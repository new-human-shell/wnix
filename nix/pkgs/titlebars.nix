# Hyprland plugins must be built against the exact compositor in the session.
{ hyprlandPlugins, fetchFromGitHub, cmake, lib }:
hyprlandPlugins.mkHyprlandPlugin {
  pluginName = "omarchy-hyprland-titlebars";
  version = "0.7.4-unstable";
  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omarchy-hyprland-titlebars";
    rev = "7e901cb8f3e9b5c04fac26ffc36a93f209307521";
    hash = "sha256-dDeuwS5SNIgst/1QZt0ODJAHJYfAWHsWmgdLawtKix4=";
  };
  nativeBuildInputs = [ cmake ];
  postInstall = ''
    install -Dm644 -t "$out/share/licenses/omarchy-hyprland-titlebars" ../LICENSE ../LICENSE.MIT
  '';
  meta = {
    description = "Floating workspace titlebars for Omarchy";
    license = with lib.licenses; [ bsd3 mit ];
  };
}
