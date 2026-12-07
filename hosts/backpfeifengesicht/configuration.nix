{
  config,
  lib,
  pkgs,
  userConfig,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/defaults.nix
    ../../modules/sshd.nix
    ../../modules/nix-ld.nix
    ../../modules/theme-mode.nix
  ];

  swapDevices = [
    {
      device = "/swapfile";
      size = 16 * 1024; # 16GB
    }
  ];

  # Logitech stuff
  hardware.logitech.wireless.enable = true;

  # USB Wi-Fi (mt7921u): power saving can add latency spikes
  networking.networkmanager.wifi.powersave = false;

  # FW-Update
  services.fwupd.enable = true;

  # Audio
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Nvidia GPU (GTX 1060 Ti / Pascal – closed-source driver required)
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = false;
    powerManagement.finegrained = false;
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
  hardware.graphics = {
    enable = true;
    enable32Bit = true; # required for Steam / Proton
  };

  # Cosmic DE
  services.desktopManager.cosmic = {
    enable = true;
    xwayland.enable = true;
  };
  services.displayManager.cosmic-greeter.enable = true;
  # Autologin straight into Plasma Bigscreen. The cosmic-greeter module
  # hardcodes start-cosmic for initial_session, so override the command.
  # Logging out (or Ctrl+Alt+F3 -> reboot) still leads to the normal greeter.
  services.displayManager.autoLogin = {
    enable = true;
    user = userConfig.username;
  };
  # NOTE: must be a single line without trailing newline, greetd renders it
  # into a TOML literal string ('...') which cannot span lines.
  services.greetd.settings.initial_session.command = lib.mkForce (
    lib.concatStringsSep " " [
      (lib.getExe' pkgs.coreutils "env")
      "XDG_SESSION_TYPE=wayland"
      "systemd-cat -t plasma-bigscreen"
      "${pkgs.kdePackages.plasma-workspace}/libexec/plasma-dbus-run-session-if-needed"
      "${pkgs.kdePackages.plasma-bigscreen}/bin/plasma-bigscreen-wayland"
    ]
  );

  # KDE Plasma (test): Plasma Bigscreen = controller-friendly TV session.
  # Selectable in the greeter next to COSMIC; COSMIC stays the default.
  services.desktopManager.plasma6.enable = true;
  # cosmic.nix sets QT_QPA_PLATFORMTHEME=qt5ct globally. In Plasma that makes
  # Qt apps fall back to the portal settings theme, which deadlocks against
  # xdg-desktop-portal(-kde) startup (25s timeouts: slow session start and
  # the Bigscreen input handler losing its portal). Let Plasma pick "kde".
  qt.platformTheme = null;
  services.displayManager.sessionPackages = [ pkgs.kdePackages.plasma-bigscreen ];

  # Steam + gaming
  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    dedicatedServer.openFirewall = false;
    gamescopeSession.enable = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
    ];
  };
  programs.gamemode.enable = true;
  hardware.steam-hardware.enable = true;

  # Passwordless sudo for exactly one command, so Claude Code can run test
  # rebuilds. Note: effectively root for anyone who can edit the flake.
  security.sudo.extraRules = [
    {
      users = [ userConfig.username ];
      commands = [
        {
          command = "/run/current-system/sw/bin/nixos-rebuild test --flake ${userConfig.homeDir}/nixos-config";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  # Flatpak
  services.flatpak.enable = true;

  # Bootloader
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  nixpkgs.config.allowUnfree = true;

  # Default User
  users.users.${userConfig.username}.extraGroups = [
    "networkmanager"
    "wheel"
    "docker"
    "libvirtd"
    "input"
  ];

  # Enable Bluetooth
  hardware.bluetooth.enable = true;

  # Pass COLORTERM variable in ssh sessions
  programs.ssh.extraConfig = ''
    Host *
      SendEnv COLORTERM
  '';

  # System Packages
  environment.systemPackages = with pkgs; [
    vim
    git
    podman-compose
    nil
    home-manager
    kdePackages.plasma-bigscreen
    kdePackages.kdeconnect-kde # QML module org.kde.kdeconnect needed by the Bigscreen homescreen
  ];

  # System fonts
  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
    ubuntu-classic
  ];

  # User Programs
  programs.firefox.enable = true;

  # Key remapping (kernel-level, works on Wayland)
  services.keyd = {
    enable = true;
    keyboards.default = {
      ids = [ "*" ];
      settings.main = {
        capslock = "escape";
        escape = "grave";
      };
    };
  };

  # Services
  services.printing.enable = true;

  ## Virtualization
  virtualisation.podman = {
    enable = true;
  };

  virtualisation.docker = {
    enable = true;
    rootless = {
      enable = true;
      setSocketVariable = true;
    };
  };

  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = true;
    };
  };

  # DO NOT CHANGE
  system.stateVersion = "25.05";
}
