{
  config,
  pkgs,
  lib,
  mkScheme,
  colorParams,
  osConfig,
  ...
}:
let
  activeScheme =
    if osConfig.theme.mode == "dark" then
      mkScheme colorParams.darkModeScheme
    else
      mkScheme colorParams.lightModeScheme;

  # Black video on Netflix with the proprietary Nvidia driver (Pascal) on Wayland:
  # disable GPU video decode so frames are rendered via the software path,
  # and run via XWayland instead of native Wayland.
  # Autologin never unlocks the keyring, so keep Chrome from asking for it.
  chrome = pkgs.google-chrome.override {
    commandLineArgs = lib.concatStringsSep " " [
      "--password-store=basic"
      "--ozone-platform=x11"
    ];
  };

  # Streaming "kiosk" apps: Chrome app window (no browser UI), fullscreen,
  # own Chrome profile each (see kioskExec). Widevine is bundled with Chrome,
  # which the DRM services need. YouTube uses the TV (Leanback) UI, built for
  # remote/d-pad navigation.
  kioskApps = [
    {
      id = "netflix";
      name = "Netflix";
      url = "https://www.netflix.com/browse";
    }
    {
      id = "youtube-tv";
      name = "YouTube";
      url = "https://www.youtube.com/tv";
    }
    {
      id = "prime-video";
      name = "Prime Video";
      url = "https://www.primevideo.com/";
    }
    {
      id = "paramount-plus";
      name = "Paramount+";
      url = "https://www.paramountplus.com/de/";
    }
  ];

  # Icons: Colloid has matching rounded-square icons for Netflix, YouTube and
  # Prime Video. Paramount+ is not in any icon theme in nixpkgs, so build one in
  # the same style from the simple-icons glyph (Prime Video is no longer in
  # simple-icons, hence the mix).
  colloidApps = "${pkgs.colloid-icon-theme}/share/icons/Colloid-Light/apps/scalable";
  paramountGlyph = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/simple-icons/simple-icons/16.40.0/icons/paramountplus.svg";
    hash = "sha256-a4p3ciImbu/bCLlzfO+XzezxAUP1QC0GY09hWxJ4Ufk=";
  };
  paramountPath = builtins.head (
    builtins.match ".*<path d=\"([^\"]*)\".*" (builtins.readFile paramountGlyph)
  );
  paramountIcon = pkgs.writeText "kiosk-paramount-plus.svg" ''
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
      <rect width="64" height="64" rx="14" fill="#0064FF"/>
      <g transform="translate(10 10) scale(1.8333)" fill="#fff"><path d="${paramountPath}"/></g>
    </svg>
  '';
  kioskIcons = {
    netflix = "${colloidApps}/netflix.svg";
    youtube-tv = "${colloidApps}/youtube.svg";
    prime-video = "${colloidApps}/primevideo.svg";
    paramount-plus = paramountIcon;
  };
  kioskIconName = app: "kiosk-${app.id}";
  # Every app gets its own --user-data-dir (= its own Chrome process). With a
  # shared profile the launch is forwarded to the already running Chrome, which
  # ignores --start-fullscreen and opens a default-sized window; KWin then
  # forces it to fullscreen but Chrome keeps painting only ~74% of the screen.
  # Downside: each app needs its own login (once).
  kioskExec =
    app:
    lib.concatStringsSep " " [
      "${chrome}/bin/google-chrome-stable"
      "--user-data-dir=${config.home.homeDirectory}/.config/chrome-kiosk/${app.id}"
      "--no-first-run"
      "--no-default-browser-check"
      "--app=${app.url}"
      "--start-fullscreen"
    ];

  # Plasma Bigscreen favorites (pinned apps on the home screen).
  # Format of ~/.config/bigscreen-favs: see FavsManager::saveFavsList in
  # plasma-bigscreen. entryPath is the .desktop Exec line, desktopPath its file.
  appsDir = "/etc/profiles/per-user/milan/share/applications";
  bigscreenFavs = [
    {
      name = "Ghostty";
      comment = "A terminal emulator";
      icon = "com.mitchellh.ghostty";
      categories = "System,TerminalEmulator";
      desktop = "com.mitchellh.ghostty.desktop";
      exec = "ghostty --gtk-single-instance=true";
    }
    {
      name = "Google Chrome";
      comment = "Access the Internet";
      icon = "google-chrome";
      categories = "Network,WebBrowser";
      desktop = "google-chrome.desktop";
      exec = "${chrome}/bin/google-chrome-stable %U";
    }
    {
      name = "Zed";
      comment = "A high-performance, multiplayer code editor.";
      icon = "zed";
      categories = "Utility,TextEditor,Development,IDE";
      desktop = "dev.zed.Zed.desktop";
      exec = "zeditor %U";
    }
  ]
  ++ map (app: {
    inherit (app) name;
    comment = "${app.name} (kiosk)";
    icon = kioskIconName app;
    categories = "AudioVideo,Video";
    desktop = "${app.id}.desktop";
    exec = kioskExec app;
  }) kioskApps;
  bigscreenFavsFile = pkgs.writeText "bigscreen-favs" (
    lib.concatStrings (
      lib.imap0 (i: f: ''
        [Favs][${toString i}]
        categories=${f.categories}
        comment=${f.comment}
        desktopPath=${appsDir}/${f.desktop}
        entryPath=${f.exec}
        icon=${f.icon}
        name=${f.name}
        startupNotify=true
        storageId=${f.desktop}

      '') bigscreenFavs
    )
  );
in
{
  imports = [
    ../../modules/home/defaults.nix
    ../../modules/home/ghostty.nix
    ../../modules/home/zed.nix
    ../../modules/home/firefox.nix
    ../../modules/home/zen.nix
    # Cosmic theme generation from base16 (shared with red-miso)
    ../red-miso/home/cosmic-config.nix
    ../red-miso/home/dark-light-toggle.nix
  ];

  colorScheme = lib.mkForce activeScheme;

  programs.ssh = {
    extraConfig = "
      SendEnv COLORTERM
    ";
  };

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  home.stateVersion = "25.05";

  # Install Packages
  home.packages = with pkgs; [
    thunderbird
    sops
    mission-center
    wl-clipboard-x11
    claude-code
    codebook
    nixd
    chrome
    zen-browser
    proton-authenticator
    upscayl
    photocraft
  ];

  home.sessionVariables = {
    ISABELLE_HOME = "/home/milan/.isabelle";
  };

  programs.sioyek.bindings = {
    "next_page" = "J";
    "previous_page" = "K";
  };

  programs.sioyek = {
    enable = true;
    config = {
      "should_launch_new_window" = "1";
    };
  };

  # Desktop entries for the kiosk apps (picked up by Bigscreen's app list)
  xdg.desktopEntries = lib.listToAttrs (
    map (app: {
      name = app.id;
      value = {
        inherit (app) name;
        exec = kioskExec app;
        icon = kioskIconName app;
        categories = [
          "AudioVideo"
          "Video"
        ];
        startupNotify = true;
      };
    }) kioskApps
  );

  # Install the kiosk icons into the hicolor theme under a unique name
  xdg.dataFile = lib.mapAttrs' (
    id: src: lib.nameValuePair "icons/hicolor/scalable/apps/kiosk-${id}.svg" { source = src; }
  ) kioskIcons;

  # Seed the Bigscreen favorites once. Bigscreen writes this file itself when
  # you edit favorites in its UI, so never overwrite an existing one (delete
  # ~/.config/bigscreen-favs to re-seed from this config).
  home.activation.seedBigscreenFavs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    favs="$HOME/.config/bigscreen-favs"
    if [ ! -e "$favs" ]; then
      run install -D -m 600 ${bigscreenFavsFile} "$favs"
    fi
  '';

  # Default terminal (xdg-terminal-exec spec) -> Ghostty
  xdg.configFile."xdg-terminals.list".text = ''
    com.mitchellh.ghostty.desktop
  '';

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "x-scheme-handler/terminal" = "com.mitchellh.ghostty.desktop";
      "text/html" = "zen.desktop";
      "x-scheme-handler/http" = "zen.desktop";
      "x-scheme-handler/mailto" = "thunderbird.desktop";
      "message/rfc822" = "thunderbird.desktop";
      "x-scheme-handler/mid" = "thunderbird.desktop";
      "text/calendar" = "thunderbird.desktop";
      "application/ics" = "thunderbird.desktop";
      "x-scheme-handler/webcal" = "thunderbird.desktop";
      "x-scheme-handler/webcals" = "thunderbird.desktop";
      "x-scheme-handler/https" = "zen.desktop";
      "application/xhtml+xml" = "zen.desktop";
    };
  };

}
