{ pkgs, ... }:
{
  # The model travels with the system. Linking an agent needs neither a
  # second subscription nor a model download to enable local dictation.
  environment.etc."wnix/ggml-base.en.bin".source = pkgs.fetchurl {
    url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/5359861c739e955e79d9a303bcbc70fb988958b1/ggml-base.en.bin";
    sha256 = "a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002";
  };

  environment.systemPackages = with pkgs; [ voxtype wtype wl-clipboard ];

  # omarchy-agent-dictation starts this only after a successful link, or on
  # subsequent logins with Voxtype selected. Hyprland owns the key bindings.
  systemd.user.services.voxtype = {
    description = "wnix local dictation";
    partOf = [ "graphical-session.target" ];
    path = with pkgs; [ wtype wl-clipboard ];
    serviceConfig = {
      Type = "exec";
      ExecStart = "${pkgs.voxtype}/bin/voxtype -q daemon";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
