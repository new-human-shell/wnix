{ runCommand, fontconfig, imagemagick, noto-fonts }:

runCommand "wnix-logo.png" { nativeBuildInputs = [ imagemagick ]; } ''
  export FONTCONFIG_FILE=${fontconfig}/etc/fonts/fonts.conf
  export XDG_CACHE_HOME="$TMPDIR"
  magick -background black -fill white \
    -font "${noto-fonts}/share/fonts/noto/NotoSansMono.ttf" \
    -pointsize 252 label:'~ @' -trim +repage -resize 392x392 \
    -gravity center -extent 512x512 -strip PNG24:"$out"
''
