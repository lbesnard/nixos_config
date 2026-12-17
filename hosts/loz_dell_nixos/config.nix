{
  config,
  pkgs,
  pkgs-unstable,
  pkgs-darktable,
  lib,
  host,
  username,
  options,
  ...
}:
let
  inherit (import ./variables.nix) keyboardLayout consoleKeyMap;
  appimage-run-with-gl = pkgs.appimage-run.override {
    extraPkgs = pkgs: [ pkgs.mesa ];
  };
  joplin = pkgs.callPackage ./joplin.nix { };
  task-tui = pkgs.callPackage ./task-tui.nix { };
  terminal-browser = pkgs.callPackage ./terminal-browser.nix { };
  # ranger's "ueberzug" preview method spawns a binary literally named `ueberzug` and talks
  # a JSON-lines protocol to it; ueberzugpp implements the same protocol. Force the kitty
  # graphics protocol backend: auto-detection picks x11 (via XWayland) under Hyprland,
  # which pops a real floating window instead of drawing inline.
  ueberzug-compat = pkgs.writeShellScriptBin "ueberzug" ''
    exec ${pkgs.ueberzugpp}/bin/ueberzugpp "$@" --output kitty
  '';
in
{
  # Override ipu6-camera-hal to build with ipu6epmtl platform plugin.
  # Nixpkgs ships with -DIPU_VERSIONS=ipu6 (generic) but the Meteor Lake
  # camera HAL needs ipu6epmtl.so — which only exists when built with
  # -DIPU_VERSIONS=ipu6epmtl.
  nixpkgs.overlays = [
    (_final: prev: {
      ipu6-camera-hal = prev.ipu6-camera-hal.overrideAttrs (old: {
        cmakeFlags = builtins.map
          (f: if lib.strings.hasPrefix "-DIPU_VERSIONS=" f then "-DIPU_VERSIONS=ipu6epmtl" else f)
          old.cmakeFlags;
      });
    })
    # deno's rusty-v8 fails to build on the current nixpkgs pin (gn/clang toolchain
    # assertion in gcc_toolchain.gni); switch yt-dlp's JS runtime to nodejs, which
    # yt-dlp supports natively via the jsRuntime override point.
    (final: prev: {
      yt-dlp = prev.yt-dlp.override { jsRuntime = final.nodejs; };
    })
    # nixpkgs 26.11's mycli (2.20.0) declares pycryptodomex~=3.23.0 in its
    # pyproject, but nixpkgs ships pycryptodomex 3.24.1 — relax the pin like
    # mycli's own package.nix already does for sqlglot/sqlparse/click.
    (final: prev: {
      mycli = prev.mycli.overridePythonAttrs (old: {
        pythonRelaxDeps = (old.pythonRelaxDeps or [ ]) ++ [ "pycryptodomex" ];
      });
    })
    # nixpkgs ships scrcpy 4.1; bump to 5.0.1
    (final: prev: {
      scrcpy = prev.scrcpy.overrideAttrs (old: rec {
        version = "5.0.1";
        buildInputs = old.buildInputs ++ [ final.libdrm ];
        src = final.fetchFromGitHub {
          owner = "Genymobile";
          repo = "scrcpy";
          tag = "v${version}";
          hash = "sha256-zms3jDqo8CgIyaAglw13dAF0OP7mCP18Z2nIWyq0Thg=";
        };
        prebuilt_server = final.fetchurl {
          name = "scrcpy-server";
          inherit version;
          url = "https://github.com/Genymobile/scrcpy/releases/download/v${version}/scrcpy-server-v${version}";
          hash = "sha256-dk6295gR1SEf6d80ESCIK6mZTHphuJfXvz+2YuU7xTY=";
        };
        postInstall = ''
          mkdir -p "$out/share/scrcpy"
          ln -s "${prebuilt_server}" "$out/share/scrcpy/scrcpy-server"
          wrapProgram "$out/bin/scrcpy" --prefix PATH : "${final.android-tools}/bin"
        '';
      });
    })
  ];

  imports = [
    ./tailscale.nix
    ./hardware.nix
    ./mounts.nix
    ./users.nix
    ./switch-frame-tap.nix
    # ./zoomus.nix
    ../../modules/amd-drivers.nix
    ../../modules/nvidia-drivers.nix
    ../../modules/nvidia-prime-drivers.nix
    ../../modules/intel-drivers.nix
    ../../modules/vm-guest-services.nix
    ../../modules/local-hardware-clock.nix
  ];

  boot = {
    # The out-of-tree ov02e10 from ipu6-drivers installs under updates/ and
    # shadows the in-tree driver. It fails to probe on this laptop
    # ("failed to find sensor: -121"); the in-tree one works, so drop it.
    kernelPackages = pkgs.linuxPackages_zen.extend (
      _self: super: {
        ipu6-drivers = super.ipu6-drivers.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            find $out -name 'ov02e10.ko*' -delete
          '';
        });
      }
    );
    # This is for OBS Virtual Cam Support
    # intel_ipu6_psys is loaded via udev (hardware.ipu6) — not listed here to avoid
    # systemd-modules-load timeout during live switch activations.
    kernelModules = [ "v4l2loopback" ];
    extraModulePackages = [
      config.boot.kernelPackages.v4l2loopback
      # ipu6-drivers is already pulled in by hardware.ipu6.enable
    ];
    # Needed For Some Steam Games
    kernel.sysctl = {
      "vm.max_map_count" = 2147483642;
    };
    # Meteor Lake i915 + s2idle has known resume glitches/freezes tied to
    # Panel Self Refresh; disabling PSR trades a bit of power for reliability.
    kernelParams = [ "i915.enable_psr=0" ];
    # Bootloader.
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    # Make /tmp a tmpfs
    tmp = {
      useTmpfs = false;
      tmpfsSize = "30%";
    };
    # Appimage Support
    binfmt.registrations.appimage = {
      wrapInterpreterInShell = false;
      interpreter = "${appimage-run-with-gl}/bin/appimage-run";
      recognitionType = "magic";
      offset = 0;
      mask = ''\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff'';
      magicOrExtension = ''\x7fELF....AI\x02'';
    };
    plymouth.enable = true;
  };

  # Styling Options
  stylix = {
    enable = true;
    image = ../../config/wallpapers/beautifulmountainscape.jpg;
    # base16Scheme = {
    #   base00 = "232136";
    #   base01 = "2a273f";
    #   base02 = "393552";
    #   base03 = "6e6a86";
    #   base04 = "908caa";
    #   base05 = "e0def4";
    #   base06 = "e0def4";
    #   base07 = "56526e";
    #   base08 = "eb6f92";
    #   base09 = "f6c177";
    #   base0A = "ea9a97";
    #   base0B = "3e8fb0";
    #   base0C = "9ccfd8";
    #   base0D = "c4a7e7";
    #   base0E = "f6c177";
    #   base0F = "56526e";
    # };
    polarity = "dark";
    opacity.terminal = 0.8;
    cursor.package = pkgs.bibata-cursors;
    cursor.name = "Bibata-Modern-Ice";
    cursor.size = 24;
    fonts = {
      monospace = {
        package = pkgs.nerd-fonts.jetbrains-mono;
        name = "JetBrainsMono Nerd Font Mono";
      };
      sansSerif = {
        package = pkgs.montserrat;
        name = "Montserrat";
      };
      serif = {
        package = pkgs.montserrat;
        name = "Montserrat";
      };
      sizes = {
        applications = 12;
        terminal = 15;
        desktop = 11;
        popups = 12;
      };
    };
  };

  # Extra Module Options
  drivers.amdgpu.enable = false;
  drivers.nvidia.enable = false;
  drivers.nvidia-prime = {
    enable = false;
    intelBusID = "";
    nvidiaBusID = "";
  };
  drivers.intel.enable = true;
  vm.guest-services.enable = false;
  local.hardware-clock.enable = false;

  # Enable networking
  networking.networkmanager.enable = true;
  # networking.networkmanager.insertNameservers = [
  #   "1.1.1.1"
  #   "9.9.9.9"
  # ];
  networking.hostName = host;
  networking.nameservers = [
    "1.1.1.1"
    "9.9.9.9"
  ]; # cloudflare
  networking.timeServers = options.networking.timeServers.default ++ [ "pool.ntp.org" ];

  networking.hosts = {
    "100.92.18.39" = [
      "brownfunk.home"
      "brownfunk.lan"
    ];
    "100.107.210.10" = [
      "beefunk.home"
      "beefunk.lan"
    ];
    "100.65.194.124" = [
      "evryfunk.home"
      "evryfunk.lan"
    ];
    "100.126.163.130" = [
      "evrynucfunk.home"
      "evrynucfunk.lan"
    ];
  };

  # Set your time zone.
  time.timeZone = "Australia/Hobart";
  # services.automatic-timezoned.enable = true;

  # Select internationalisation properties.
  i18n.defaultLocale = "en_AU.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_AU.UTF-8";
    LC_IDENTIFICATION = "en_AU.UTF-8";
    LC_MEASUREMENT = "en_AU.UTF-8";
    LC_MESSAGES = "en_AU.UTF-8";
    LC_MONETARY = "en_AU.UTF-8";
    LC_NAME = "en_AU.UTF-8";
    LC_NUMERIC = "en_AU.UTF-8";
    LC_PAPER = "en_AU.UTF-8";
    LC_TELEPHONE = "en_AU.UTF-8";
    LC_TIME = "en_AU.UTF-8";
  };

  i18n.supportedLocales = [
    "en_AU.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
    "C.UTF-8/UTF-8"
  ];

  programs = {
    firefox.enable = false;
    starship = {
      enable = true;
      settings = {
        add_newline = false;
        buf = {
          symbol = " ";
        };
        c = {
          symbol = " ";
        };
        directory = {
          read_only = " 󰌾";
        };
        docker_context = {
          symbol = " ";
        };
        fossil_branch = {
          symbol = " ";
        };
        git_branch = {
          symbol = " ";
        };
        golang = {
          symbol = " ";
        };
        hg_branch = {
          symbol = " ";
        };
        hostname = {
          ssh_symbol = " ";
        };
        lua = {
          symbol = " ";
        };
        memory_usage = {
          symbol = "󰍛 ";
        };
        meson = {
          symbol = "󰔷 ";
        };
        nim = {
          symbol = "󰆥 ";
        };
        nix_shell = {
          symbol = " ";
        };
        nodejs = {
          symbol = " ";
        };
        ocaml = {
          symbol = " ";
        };
        package = {
          symbol = "󰏗 ";
        };
        python = {
          symbol = " ";
        };
        rust = {
          symbol = " ";
        };
        swift = {
          symbol = " ";
        };
        zig = {
          symbol = " ";
        };
      };
    };
    dconf.enable = true;
    seahorse.enable = true;
    fuse.userAllowOther = true;
    mtr.enable = true;
    gnupg.agent = {
      enable = true;
      enableSSHSupport = false; # SSH is handled by gcr-ssh-agent (gnome-keyring)
    };
    virt-manager.enable = true;
    steam = {
      enable = true;
      gamescopeSession.enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
    };
    thunar = {
      enable = true;
      plugins = with pkgs; [
        thunar-archive-plugin
        thunar-volman
      ];
    };
  };

  nixpkgs.config.allowUnfree = true;

  users = {
    mutableUsers = true;
  };

  # use for sshfs defined in hhardware.nix, using hosts ssh key (public key to be added in authorized_keys of remote machine!)
  programs.ssh.knownHosts = {
    brownfunk = {
      extraHostNames = [
        "brownfunk.lan"
        "brownfunk.home"
        "100.92.18.39"
      ];
      publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJeCimucwc0L/F1N3cvKZCJ63KsAql+VXqGsvMXI8jCe";
    };
  };

  environment.systemPackages = with pkgs; [
    x2goclient

    # Development & Programming
    gcc
    openjdk
    gem
    lua
    cargo
    ruby
    gnumake
    tree-sitter
    ghostscript
    neovim
    neovide
    luajitPackages.luarocks
    chafa
    micromamba
    poetry
    pkgs-unstable.uv
    nodejs
    perl
    python3
    pyenv
    bat
    delta
    diff-so-fancy
    fd
    fzf
    jq
    yq
    sad
    silver-searcher-ng
    ripgrep
    pkg-config
    meson
    ninja
    nh
    nixfmt

    # github
    git
    gh
    gh-dash
    lazygit
    zsh-forgit

    # System Utilities
    vim
    wget
    killall
    eza
    lsd
    bash-completion
    cockpit
    zsh
    zoxide
    autojump
    fasd
    btop
    htop
    lnav
    dfc
    duf
    lsof
    ethtool
    exiftool
    zip
    unzip
    p7zip
    unrar
    usbutils
    udiskie
    caligula # create usb bootable image
    rpi-imager
    usbimager
    rclone
    gparted
    lm_sensors
    lshw
    pciutils
    kdePackages.plasma-thunderbolt # https://nixos.wiki/wiki/Thunderbolt
    appimage-run-with-gl
    cmatrix
    lolcat
    cowsay

    poppler-utils # pdf tools

    # Networking Tools
    ungoogled-chromium
    telegram-desktop
    brave
    terminal-browser
    dig
    dnsutils
    wireshark
    termshark
    ifwifi # nmcli
    iw
    netscanner
    tcpdump
    croc
    iperf3
    awscli2
    curl
    httpie
    pkgs-unstable.tailscale
    wireguard-tools
    openvpn
    act
    aria2
    nmap
    filezilla
    transmission_4-qt
    socat

    # File & Process Management
    direnv
    nix-direnv
    nnn
    ranger
    tree
    pkgs-unstable.tmux # stable (26.05) ships 3.7b; unstable has 3.8
    tig
    viu
    pkgs-unstable.yazi # nixpkgs-26.05's yazi is too old for current plugins (e.g. piper's @since gate)
    ueberzug-compat
    ueberzugpp
    ncdu
    gnome-disk-utility
    android-tools
    scrcpy
    rmlint
    dysk

    # netcdf
    udunits
    netcdf
    nco
    netcdfcxx4
    ncview

    wineWow64Packages.stagingFull

    mariadb
    pgcli
    sqlite
    mycli

    # Multimedia & Graphics
    rmpc # mpd tui client
    ffmpeg
    vlc
    mpv
    imv
    digikam
    shotcut
    audacity
    inkscape-with-extensions
    kazam
    obs-studio
    conjure
    cheese
    imagemagick
    krita
    gimp
    (pkgs-darktable.darktable.override { withAi = true; })
    enblend-enfuse # photos staking
    hdrmerge
    rawtherapee
    hugin # panorama
    evince
    handbrake
    yt-dlp
    qimgv
    pavucontrol
    v4l-utils
    playerctl
    spotify

    # Office & Documentation
    libreoffice-qt6-fresh
    tldr
    cheat
    glow
    koreader
    calibre

    # Security & Password Management
    authenticator
    keepassxc
    pinentry-curses
    ydotool
    nssTools # certutil, for managing NSS cert DBs (e.g. Chromium's ~/.pki/nssdb)

    # Virtualisation & Containers
    virtualbox
    virt-manager
    virt-viewer
    libvirt
    libvirt-glib
    qemu
    docker_29
    docker-compose

    # Desktop & Window Management
    alacritty
    ghostty
    wofi
    dmenu
    xdotool
    keepmenu
    wdisplays
    lxqt.lxqt-policykit
    libnotify
    wl-clipboard
    networkmanagerapplet
    yad
    inxi
    hyprpicker
    brightnessctl
    swappy
    awww
    grim
    slurp
    file-roller
    swaynotificationcenter
    tuigreet
    # nwg-displays  # has issues https://github.com/nwg-piotr/nwg-displays/issues/81

    claude-code

    ansible

    # for dotfiles repo
    age
    pre-commit

    # Communication
    hugo # blog
    slack
    discord
    (pkgs-unstable.zoom-us)
    joplin # manually built
    # joplin-desktop
    # logseq  ## issue with non free package
    appflowy
    pkgs-unstable.nextcloud-client
    firefox
    # element-desktop # replaced by element installed via brave

    anki-bin # flashcards

    # task management
    taskwarrior3
    task-tui

    # games
    # emulationstation-de
    (pkgs.retroarch.withCores (
      cores: with cores; [
        snes9x # SNES
        nestopia # NES
        mgba # GBA
        mupen64plus # N64
      ]
    ))
  ];

  fonts = {
    packages = with pkgs; [
      noto-fonts-color-emoji
      noto-fonts-cjk-sans
      nerd-fonts.fira-code
      nerd-fonts.droid-sans-mono
      nerd-fonts.sauce-code-pro
      font-awesome
      material-icons
    ];
  };

  environment.variables = {
    ZANEYOS_VERSION = "2.3";
    ZANEYOS = "true";
    # terminal-browser's Kitty-graphics-protocol probe writes a query and
    # waits ~500ms for the terminal's reply on stdin. Under tmux that reply
    # never makes it back to the app (tmux answers some query sequences
    # itself instead of relaying the real terminal's response), so the probe
    # always reports "unsupported" even though this host's terminal
    # (Ghostty) supports the protocol fine outside tmux. Skip the probe.
    PIXEL_SKIP_GRAPHICS_CHECK = "1";
    # Force uv to always provision its own python-build-standalone interpreter
    # instead of picking up the Nix system Python. The system Python's ELF
    # interpreter already points at a Nix store glibc, which bypasses nix-ld's
    # NIX_LD_LIBRARY_PATH interception (see programs.nix-ld.libraries below),
    # so manylinux wheels like numpy/matplotlib fail to find libstdc++.so.6.
    # A managed uv interpreter uses the generic /lib64/ld-linux-x86-64.so.2
    # path that nix-ld does intercept, fixing this for every uv project.
    UV_PYTHON_PREFERENCE = "only-managed";
  };

  # /usr/lib64 only exists inside appimage-run's bwrap FHS environment.
  # The host linker ignores it; inside bwrap it makes libOpenGL.so.0 visible.
  programs.zsh.shellInit = ''
    export LD_LIBRARY_PATH="$LD_LIBRARY_PATH:/usr/lib64"
  '';

  # Extra Portal Configuration
  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      # pkgs.xdg-desktop-portal-kde
      pkgs.xdg-desktop-portal
    ];
    configPackages = [
      pkgs.xdg-desktop-portal-gtk
      # pkgs.xdg-desktop-portal-kde
      pkgs.xdg-desktop-portal-hyprland
      pkgs.xdg-desktop-portal
    ];
  };

  services.hardware.bolt.enable = true; # essential to have external keyboard and mouse working

  services.fwupd.enable = true; # BIOS/firmware updates via fwupdmgr

  # nsncd gets restarted several times during boot and would otherwise hit
  # systemd's start limit and stay dead
  systemd.services.nscd.startLimitIntervalSec = 0;

  # Services to start
  services = {
    xserver = {
      enable = false;
      xkb = {
        layout = "${keyboardLayout}";
        variant = "";
      };
    };
    greetd = {
      enable = true;
      settings = {
        default_session = {
          # Wayland Desktop Manager is installed only for user ryan via home-manager!
          user = username;
          # .wayland-session is a script generated by home-manager, which links to the current wayland compositor(sway/hyprland or others).
          # with such a vendor-no-locking script, we can switch to another wayland compositor without modifying greetd's config here.
          # command = "$HOME/.wayland-session"; # start a wayland session directly without a login manager
          command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd start-hyprland"; # start Hyprland with a TUI login manager
        };
      };
    };
    smartd = {
      enable = false;
      autodetect = true;
    };
    libinput.enable = true;
    fstrim.enable = true;
    gvfs.enable = true;
    openssh.enable = true;
    flatpak.enable = false;
    printing = {
      enable = true;
      drivers = [
        # pkgs.hplipWithPlugin
      ];
    };
    gnome.gnome-keyring.enable = true;
    gnome.gcr-ssh-agent.enable = true;
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    ipp-usb.enable = true;
    syncthing = {
      enable = false;
      user = "${username}";
      dataDir = "/home/${username}";
      configDir = "/home/${username}/.config/syncthing";
    };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      wireplumber.enable = true;
    };
    nfs.server.enable = false;
  };
  systemd.services.flatpak-repo = {
    path = [ pkgs.flatpak ];
    script = ''
      flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    '';
  };

  # for keepmenu
  systemd.packages = [ pkgs.ydotool ];
  systemd.user.services.ydotool.wantedBy = [ "default.target" ];
  programs.hyprland.enable = true;
  programs.ydotool.enable = true; # add ydotool to group to user

  # AWS
  # age.identityPaths = [ "/home/${username}/.ssh/id_rsa" ];
  age.identityPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  age.secrets.aws_cred = {
    file = ../../secrets/aws_cred.age;
    path = "/home/${username}/.aws/credentials";
    owner = "${username}";
    mode = "700";
    group = "users";
    symlink = false;
  };

  # tailscale
  # age.secrets.tailscale_token = {
  #     file = ../../secrets/tailscale_token.age;
  #     };

  programs.nix-ld.enable = true;
  programs.zsh.enable = true; # required for zsh to be a valid login shell (/etc/shells)
  programs.nix-ld.libraries = with pkgs; [
    micromamba
    poetry
    stdenv.cc.cc.lib
  ];
  hardware.sane = {
    enable = true;
    extraBackends = [ pkgs.sane-airscan ];
    disabledDefaultBackends = [ "escl" ];
  };

  # Extra Logitech Support
  hardware.logitech.wireless.enable = false;
  hardware.logitech.wireless.enableGraphical = false;

  # Intel IPU6 webcam (Core Ultra / Meteor Lake on Dell Latitude)
  # Enables ipu6epmtl camera HAL + libcamera bridge so apps can use the built-in camera
  hardware.ipu6 = {
    enable = true;
    platform = "ipu6epmtl";
  };

  # AR0234 sensor only supports 1280x960 and 1920x1200 (4:3).
  # - height=960 fixes the default 1280x720 the HAL rejects
  # - pipeline caps force icamerasrc to negotiate 1280x960 from the start,
  #   rather than defaulting to 1920x1080 NV12 which also gets rejected
  services.v4l2-relayd.instances.ipu6 = {
    input.pipeline = lib.mkForce "icamerasrc ! capsfilter caps=video/x-raw,format=NV12,width=1280,height=960,framerate=30/1";
    input.height = 960;
  };

  # Bluetooth Support
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;

  services.cockpit = {
    enable = true;
    port = 9090;
    openFirewall = true; # Please see the comments section
    settings = {
      WebService = {
        AllowUnencrypted = true;
      };
    };
  };

  systemd.sockets."cockpit" = {
    socketConfig = {
      ListenStream = 9090;
    };
  };

  # Trust the beefunk.home/beefunk.lan self-signed certificate system-wide
  security.pki.certificateFiles = [ ./beefunk.crt ];

  # Security / Polkit
  security.rtkit.enable = true;
  security.polkit.enable = true;
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (
        subject.isInGroup("users")
          && (
            action.id == "org.freedesktop.login1.reboot" ||
            action.id == "org.freedesktop.login1.reboot-multiple-sessions" ||
            action.id == "org.freedesktop.login1.power-off" ||
            action.id == "org.freedesktop.login1.power-off-multiple-sessions"
          )
        )
      {
        return polkit.Result.YES;
      }
    })
  '';
  security.pam.services.swaylock = {
    text = ''
      auth include login
    '';
  };

  # missing from default zaneyos config
  # https://0xda.de/blog/2024/07/framework-and-nixos-locking-customization/
  security.pam.services.hyprlock = { };
  security.pam.services.greetd.enableGnomeKeyring = true;

  # Optimization settings and garbage collection automation
  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = [ "https://hyprland.cachix.org" ];
      trusted-public-keys = [ "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc=" ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };
  };

  # Virtualization / Containers
  virtualisation.libvirtd.enable = true;
  # virtualisation.docker.enable = true;
  virtualisation.docker = {
    enable = true;
    package = pkgs.docker_29;
  };

  # OpenGL
  hardware.graphics = {
    enable = true;
  };

  console.keyMap = "${consoleKeyMap}";

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;
  # ...
  networking.firewall = {
    # enable the firewall
    enable = true;

    # always allow traffic from your Tailscale network
    trustedInterfaces = [ "tailscale0" ];

    # allow the Tailscale UDP port through the firewall
    allowedUDPPorts = [ config.services.tailscale.port ];

    # let you SSH in over the public internet
    allowedTCPPorts = [ 22 ];
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?

}
