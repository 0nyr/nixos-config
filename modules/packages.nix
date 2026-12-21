{ config, pkgs, pkgs-stable, lib, ... }:

let
  kenzaeVlc = pkgs.symlinkJoin {
    name = "vlc-kenzae";
    paths = [ pkgs.vlc ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/vlc" --set-default QT_SCALE_FACTOR 1.5
      rm "$out/share/applications/vlc.desktop"
      substitute ${pkgs.vlc}/share/applications/vlc.desktop "$out/share/applications/vlc.desktop" \
        --replace-fail ${pkgs.vlc}/bin/vlc "$out/bin/vlc"
    '';
  };
in {
  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    ###### UNSTABLE PACKAGES (latest features, frequent updates) ######
    
    # CLI tools and utilities
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    ripgrep # Fast text search, provides `rg`
    wget
    git
    gh # GitHub CLI
    unzip
    direnv
    fastfetch # Note: 'neofetch' has been removed because it is unmaintained upstream.
    lshw # for hardware information
    htop
    tree
    openssl
    usbutils
    appimage-run
    python3 # for scripting (add no packages here, use dev shell instead)
    sshpass
    wireguard-tools # VPN
    openvpn # VPN
    openconnect # VPN
    killall # for killing processes
    tmux # terminal multiplexer
    ffmpeg-full # Complete, cross-platform solution to record, convert and stream audio and video
    hw-probe # for hardware and driver probing $ sudo -E hw-probe -all -upload

    # Sway (Wayland) packages
    mesa-demos # for testing nvidia offloading. $ glxgears -info
    wofi # Application launcher
    waybar # Status bar
    pamixer # for waybar audio
    rofi # Alternate application launcher for Wayland
    wl-clipboard # Clipboard utilities for Wayland
    wl-mirror # mirror/clone an output onto another for screen-sharing / presentations (Sway has no native clone)
    swaylock # Screen locker for Wayland
    swayidle # Idle management daemon for Wayland
    swaynotificationcenter # Notification center for Sway, compatible with other Wayland compositors
    libnotify # provides notify-send (used by scripts to post desktop notifications)
    awww # Wayland wallpapers
    pipewire # Audio and video routing and processing
    wireplumber # Session and policy manager for Pipewire
    qt5.qtwayland # QT5 support for Wayland
    qt6.qtwayland # QT6 support for Wayland
    brightnessctl # for screen brightness
    kitty # terminal
    grim # screenshot functionality
    slurp # screenshot functionality
    syncthing # continuous file synchronization program
    syncthingtray # System tray app for Syncthing
    megasync # MEGA cloud sync

    # Applications (unstable - benefit from frequent updates)
    brave # browser - security updates
    vscode.fhs # IDE - frequent updates
    eclipses.eclipse-java # IDE
    discord # chat
    libreoffice # office suite
    obsidian # note taking app - frequent updates
    pdfannots2json # command line utility for Obsidian (Zotero Integration plugin)
    krita # painting and image editing
    pixelorama # pixel art editor
    inkscape # vector graphics editor
    (if config.networking.hostName == "kenzae" then kenzaeVlc else vlc) # media player
    tenacity # audio editor, fork of Audacity
    davinci-resolve # video editor - frequent updates
    blender # 3D modeling and video editing - frequent updates
    obs-studio # screen recording
    simplescreenrecorder # screen recording
    kooha # screen recording
    telegram-desktop # messaging app
    wechat # messaging app
    audacious # audio player

    # Games
    prismlauncher # For Minecraft
  ] ++ lib.optional (!config.programs.thunderbird.enable) pkgs.thunderbird ++ (with pkgs-stable; [
    ###### STABLE PACKAGES (rock-solid, infrequent changes) ######
    
    # Gnome apps - stable, reliable, don't need latest versions
    gedit
    gnome-terminal
    nautilus 
    gnome-tweaks
    evince # pdf reader
    gnome-calculator
    eog # image viewer
    gnome-calendar
    gnome-system-monitor

    # KDE apps
    kdePackages.dolphin # KDE file explorer

    # System utilities - stability preferred
    gparted
    networkmanagerapplet # for network applet on bar
    # (sound utilities and pciutils live in modules/sound.nix)
    keepassxc # password manager
    # Zotero from stable: on unstable (2026-11-13) it still wraps Firefox ESR 140,
    # which is end-of-life and marked insecure, so it refuses to evaluate.
    zotero # reference manager for research
    blueman # bluetooth manager (blueberry was removed from nixpkgs as unmaintained)
    zoom-us # video conference
    # ventoy-full # makebootable usb - temporarily disabled due to being insecure
    nwg-look # for theming GTK apps
    libsForQt5.qtstyleplugin-kvantum # for theming QT apps
  ]);

  # Keyring-backed secrets (API keys, the ANR-MAMUT gh token, the `gh-mamut`
  # wrapper) now live in modules/keyring-secrets.nix, together with the
  # `secret-tool` client they depend on.
}
