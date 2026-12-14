{ runCommand, librsvg }:

runCommand "wnix-installer-icon" { nativeBuildInputs = [ librsvg ]; } ''
  theme="$out/share/icons/hicolor"
  install -Dm644 ${./wnix-installer.svg} "$theme/scalable/apps/wnix-installer.svg"
  for size in 16 22 24 32 48 512; do
    directory="$theme/''${size}x$size/apps"
    mkdir -p "$directory"
    rsvg-convert -w "$size" -h "$size" ${./wnix-installer.svg} > "$directory/wnix-installer.png"
  done
''
