# Jason’s original configuration, kept for reference. Apply settings in configuration.nix.

# #########################
# ### configuration.nix ###
# #########################
#
# { pkgs, lib, ... }:
#
# let
#
#   user = "user";
#
#   pythonWithPackages = python: python.withPackages (ps: with ps; [
#     pip
#     build
#     pytest
#     setuptools
#     cython
#     twine
#
#     ipython
#     sly
#     curio
#
#     requests
#     beautifulsoup4
#     selenium
#     yt-dlp
#
#     numpy
#     sympy
#     editdistance
#     scipy
#     pandas
#     matplotlib
#     pycairo
#     pyqt6
#     seaborn
#     scikit-learn
#     h5py
#     pillow
#     lz4
#
#     google-auth-oauthlib
#     google-api-python-client
#     geoip2
#   ]);
#
#   python313 = pythonWithPackages pkgs.python313;
#   python314 = pythonWithPackages pkgs.python314;
#   python314FreeThreading = pythonWithPackages pkgs.python314FreeThreading;
#   #python315FreeThreading = pythonWithPackages pkgs.python315FreeThreading;
#
# in
#
# {
#
#   networking.hostName = "wnix";
#
#   # system
#   environment.systemPackages = with pkgs; [
#     # Root Enterprise
#     yhwh
#     lord
#     root-exec
#     grug
#     vision
#     noelf
#     # root-man
#     # radicalize
#     # (python3.withPackages (_: [ root-assure ]))
#
#     git
#     # gh
#     # google-chrome
#     gnumake
#     # stdenv.cc
#     # vim-full
#     # gnome-terminal
#     # tmux
#     # ranger
#     curl
#     # wget
#     openssh
#     # gnupg
#     # pinentry-gnome3
#     ripgrep
#     # jq
#     # tree
#     # file
#     # unzip
#     # zip
#     # p7zip
#     # rsync
#     # htop
#     # lsof
#     # pciutils
#     # alsa-utils
#     # cryptsetup
#     # btrfs-progs
#     # e2fsprogs
#     # dosfstools
#     # efibootmgr
#     # xclip
#     # wl-clipboard
#     # xdotool
#     # inotify-tools
#     # man-pages
#     # cowsay
#     home-manager
#     # codex
#     # python3
#     # perl
#     which
#
#     # python
#     # (lib.hiPrio python314) # prefer the full environment over the bootstrap Python
#     # (pythonWithPackages python315FreeThreading)
#     # python313
#     # uv
#
#     # unix
#     # pcre
#     # acpi
#     # plocate
#     # git-filter-repo # tbrncl
#
#     # mail
#     # msmtp
#     # mailutils
#
#     # formats
#     # cpio
#     # pigz
#     # qpdf # for zlib-flate
#     # dos2unix
#
#     # build
#     # nasm
#     # bison
#     # clang
#     # meson
#     # ccache
#     # gnum4
#     # autoconf
#     # automake
#     # cmake
#     #cachix
#
#     # debug
#     # iw
#     # gdb
#     # xev
#     # iotop
#     # strace
#     # ltrace
#     # ethtool
#     # binwalk
#     # powertop
#     # patchelf
#     # nvme-cli
#     # dmidecode
#     # tesseract
#     # aircrack-ng
#     # universal-ctags
#     # witr # witr = why is this running
#     # busybox
#
#     # pinentry-tty
#     # pinentry-curses
#
#     # matplotlib agg non-interactive bullshit
#     # cairo
#     # mesa
#     # libglvnd
#     # qt6.qtbase
#
#     # satan
#     # system-config-printer
#
#     # x11 libs
#     # libX11
#     # libXext
#     # libXrender
#     # libXrandr
#     # libxcb
#     # libxkbcommon
#     # xcbutil
#     # xcbutilimage
#     # xcbutilkeysyms
#     # xcbutilrenderutil
#     # xcbutilwm
#     # xinit
#     # xeyes
#     # xhost
#     # libX11
#     # libxcb
#     # libXau
#     # libXdmcp
#     # libXext
#     # libXrender
#
#     #bpftrace
#     #bpftools
#     #bcc
#
#     # doc
#     # man-pages-posix
#
#     # sec
#     # foremost
#     # thc-secure-delete
#
#     # net
#     # nmap
#     # socat
#     # sshfs
#     # openvpn
#     # tcpdump
#     # arp-scan
#     # net-tools
#     # expressvpn
#     # mullvad
#
#     # tor
#     # tor
#     # torsocks
#     # tor-browser
#
#     # virt
#     # qemu
#     # docker
#     # docker-buildx
#     # docker-client
#
#     # fun
#     # sl
#     # sl2
#     # figlet
#     # toilet
#     # xcowsay
#     # cmatrix
#     # fastfetch
#     # asciiquarium
#     # espeak
#     # espeak-ng
#
#     # tty
#     # ghostty
#     # bat
#     # highlight
#     # glow
#     # rlwrap
#
#     # tty image previews in ranger
#     # ueberzugpp    # works
#     # w3m           # doesn't seem to
#     # enlightenment.terminology
#     # lsix
#
#     # mid-level
#     # glib
#     # zlib
#     # stdenv.cc.cc.lib   # provides libstdc++.so.6 which wheels often need
#     # imagemagick
#     # netpbm
#     # freetype
#     # glib
#     # dbus
#     # sqlcipher
#     # openai-whisper
#
#     # fonts for the book
#     # noto-fonts                  # hebrew, telugu, arabic, egypt, phoenician, imperial aramaic
#     # noto-fonts-cjk-sans         # chinese, japanese, korean
#     # noto-fonts-cjk-serif        # ibid
#     # noto-fonts-color-emoji      # obviously
#     # source-han-serif            # ibid
#     # culmus                      # hebrew
#     # unifont                     # i forget
#     # google-fonts                # ibid
#     # wqy_zenhei                  # cjk
#     # arphic-ukai                 # cjk
#     # arphic-uming                # cjk
#     # babelstone-han              # cjk
#     # dejavu_fonts                # standard
#     # liberation_ttf              # reasonable
#     #roboto                     # DON'T UNCOMMENT THIS, IT FUCKS UP LIGHTDM
#     # pango                       # παν語
#     # pandoc                      # obviously
#     # fontconfig                  # ibid
#     # fontforge-gtk               # ibid
#     # font-manager                # editing fonts
#
#     # the book
#     # lua
#     # texmaker
#     # texlab
#     # texliveFull
#     # ghostscript
#     # epubcheck
#     # foliate
#     #calibre
#     # wineWow64Packages.stable
#     # winetricks
#
#     # codex
#     # chatgpt
#     # chatgpt-cli
#     # bubblewrap
#     # ruby
#
#     # phone
#     # adbfs-rootless
#     # androidenv.androidPkgs.platform-tools
#     # avahi
#     # scrcpy
#     # better-adb-sync
#
#     # desktop
#     # eog
#     # glib.dev
#     # qview
#     # geeqie
#     # meld
#     # gimp
#     # ghex
#     # gedit
#     # pinta
#     # conky
#     # guake
#     # mupdf
#     # evince
#     # baobab
#     # nushell
#     # firefox
#     # dropbox
#     # gparted
#     # parallel
#     # vbindiff
#     # lazpaint
#     # inkscape
#     # obsidian
#     # xournalpp
#     # zed-editor
#     # geckodriver
#     # chromedriver
#     # poppler-utils
#     # transmission_4-gtk
#     # ffmpegthumbnailer
#     # libreoffice-stable
#
#     # git
#     # gitkraken
#     # github-desktop
#
#     # editors
#     # vscode
#     # zed-editor-fhs
#     # zod
#
#     # themes
#     # mint-themes
#     # numix-icon-theme-circle
#
#     # video
#     # vlc
#     # mpv # --vo=kitty or --vo=tct for terminal playback
#     # ffmpeg-full
#     # kdePackages.kdenlive
#     # simplescreenrecorder
#     # rnnoise-plugin
#
#     # social
#     # wechat
#     # karere # whatsapp client like wasistlos
#     # zoom-us
#     # discord
#     # slack
#
#     # games
#     # stepmania
#
#     # nix
#     # nix-bash-completions
#     # nix-prefetch-github
#     # dconf2nix
#
#     # work
#     # glab
#     # awscli2
#     # teams-for-linux
#     # gitlab-ci-local
#     # gitlab-container-registry
#     # intune-portal
#
#     # ports
#     # weatherspect
#     # (pkgs.perl.withPackages (ps: with ps; [
#     #   TermAnimation
#     #   JSON
#     #   LWP
#     # ]))
#
#     # compiling python upstream
#     # pkg-config
#     # zlib
#     # zlib.dev
#     # openssl
#     # openssl.dev
#     # bzip2
#     # bzip2.dev
#     # xz
#     # xz.dev
#     # zstd
#     # zstd.dev
#     # libffi
#     # libffi.dev
#     # readline
#     # readline.dev
#     # ncurses
#     # ncurses.dev
#     # gdbm
#     # gdbm.dev
#     # sqlite
#     # sqlite.dev
#     # libuuid
#     # libuuid.dev
#     # tk
#     # tk.dev
#     # tcl
#
#     # for fuse google drive mount
#     # rclone
#     # fuse3
#
#     # tensorflow
#     # bazel
#     # bazelisk
#
#     # raw binary machine code overlay ftw
#     # noelf
#
#     # for sudocode
#     # bc        # In the beginning
#     # gfortran  # Fortran. (1957). John Backus and his team at IBM.
#     # gnucobol  # Cobol. (1959). Designed by the CODASYL committee, partly based on Grace Hopper's FLOW-MATIC language.
#     # clisp     # Lisp. (1956 to 1960). John McCarthy developed the basics during a summer AI research project.
#     # guile     # Scheme. (1975). Guy Steele and Gerald Sussman, the "Lambda the Ultimate" papers.
#     # rustc     # Rust. (2006 to 2015). Graydon Hoare created Rust in 2006, Mozilla sponsored it in 2009. Released 2012. Stable 2015.
#     # ghc       # Haskell
#     #idris    # Dependent types (now dead)
#     # idris2    # Dependenter types
#     # lean4     # The Highest
#
#     # nodejs    # Mistakes were made
#     # exiftool  # Why is this here?
#
#     # remote lord access
#     # tailscale
#
#     # wnix
#     # cdrtools
#   ];
#
#   # Run generic Linux binaries, including Python interpreters downloaded by uv.
#   programs.nix-ld.enable = true;
#
#   networking.networkmanager.enable = true;
#   # services.tailscale.enable = true;
#
#   nix.settings = {
#     experimental-features = [ "nix-command" "flakes" ];
#     warn-dirty = false;
#     download-buffer-size = 64*(1024*1024);
#     max-jobs = "auto";
#     cores = 0; # 0 = give each build all cores (build systems may or may not use them)
#     http-connections = 50;  # faster parallel downloads
#   };
#
#   # time
#   time.timeZone = "America/Chicago";
#
#   # internationalisation
#   i18n.defaultLocale = "en_US.UTF-8";
#   i18n.extraLocaleSettings = {
#     LC_ADDRESS = "en_US.UTF-8";
#     LC_IDENTIFICATION = "en_US.UTF-8";
#     LC_MEASUREMENT = "en_US.UTF-8";
#     LC_MONETARY = "en_US.UTF-8";
#     LC_NAME = "en_US.UTF-8";
#     LC_NUMERIC = "en_US.UTF-8";
#     LC_PAPER = "en_US.UTF-8";
#     LC_TELEPHONE = "en_US.UTF-8";
#     LC_TIME = "en_US.UTF-8";
#   };
#
#   services.libinput.enable = true;
#
#   # x11 (todo: wayland)
#   services.xserver = {
#     enable = true;
#     xkb = {
#       layout = "us";
#       # layout  = "us,ara,il,in,in,ru,gr";
#       # variant = ",mac-phonetic,phonetic,hin-kagapa,tel-kagapa,phonetic,";
#     };
#   };
#
#   # desktop
#   services.xserver.desktopManager.cinnamon.enable = true;
#   services.xserver.displayManager.lightdm = {
#     enable = true;
#     greeters.gtk.enable = true;
#     greeters.slick.enable = false; # is it a bug that this is required? find out :)
#   };
#
#   # sound
#   services.pulseaudio.enable = false;
#   security.rtkit.enable = true;
#   services.pipewire = {
#     enable = true;
#     pulse.enable = true;
#     alsa.enable = true;
#     alsa.support32Bit = true;
#     wireplumber.enable = true;
#   };
#
#   # login keyring
#   security.pam.services.login.enableGnomeKeyring = true;
#   security.pam.services.lightdm.enableGnomeKeyring = true;
#   services.gnome.gcr-ssh-agent.enable = true;   # keyring for ssh keys
#   services.gnome.gnome-keyring.enable = true;  # keyring for browser/passwords
#
#   # services.openssh.enable = true;
#   services.openssh.settings = {
#     PasswordAuthentication = false;
#     PermitRootLogin = "no";
#   };
#
#   hardware.graphics.enable = true;
#
#   # dconf
#   programs.dconf.enable = true;
#
#   # vim: clipboard support
#   programs.vim = {
#     enable = true;
#     package = pkgs.vim-full;  # this is the default full-featured vim with +clipboard
#   };
#
#   # users
#   users.users.${user} = {
#     isNormalUser = true;
#     description = "User";
#     extraGroups = [ "networkmanager" "wheel" ];
#     packages = with pkgs; [
#     ];
#   };
#
#   security.sudo.enable = true;
#
#   # git (system level)
#   environment.etc."gitconfig".text = ''
#     [init]
#       defaultBranch = master
#     [pull]
#       rebase = true
#     [commit]
#       verbose = true
#   '';
#
#   home-manager = {
#     useGlobalPkgs = true;
#     useUserPackages = true;
#     backupFileExtension = "backup";
#     users.${user}.imports = [ ./home/user.nix ];
#   };
#
#   # bluetooth
#   hardware.bluetooth = {
#     enable = true;  # loads btusb
#     powerOnBoot = false;
#   };
#
#   services.blueman.enable = true;
#
#   security.polkit.enable = true;
#
#   system.stateVersion = "27.05";
# }
