{
  config,
  osConfig,
  pkgs,
  pkgs-unstable,
  localPackages,
  ...
}:
{
  imports = [
    ./home-portable.nix
    ./programs/home/mcp.nix
    ./programs/home/claude.nix
    ./programs/home/gui.nix
    ./programs/home/gtk.nix
    ./programs/home/newsboat.nix
    ./programs/home/alacritty.nix
    ./programs/home/mpv.nix
    ./programs/home/zathura.nix
    ./programs/home/rofi.nix
    ./programs/home/dunst.nix
    ./programs/home/github-notifications.nix
    ./programs/home/health-monitor-hub.nix
    ./programs/home/flameshot.nix
    ./programs/home/chrome.nix
    ./programs/home/pear-desktop.nix
    ./programs/home/local-apps.nix
  ];

  my.apps = {
    archi.enable = true;
    comfyui.enable = false;
    pear = {
      enable = true;
      plugins = {
        "performance-improvement".enable = true;
        crossfade.enable = false;
      };
    };
  };

  home = {
    username = osConfig.users.users.ms.name;
    homeDirectory = osConfig.users.users.ms.home;
    packages = [
      localPackages.jscpd
      pkgs-unstable.discord
      pkgs-unstable.pipx
    ]
    ++ (with pkgs; [
      bubblewrap
      # viber
      # calibre
      playerctl
      obsidian
      yt-dlp
      # neomutt
      pulsemixer
      pipewire
      # drawio
      localPackages.vimiv
      pkgs.nur.repos."vieb-nix".vieb
      # peekWithoutFfmpegPipeDeadlock
      telegram-desktop
      teams-for-linux
      whatsapp-electron
      # slack
      localPackages.dbeaver
      libnotify
      keepassxc
      openvpn3
      i3lock
      xautolock
      app2unit
      sxhkd
      smem
      atop
      pagemon
      swapview
    ]);
  };

  xresources.properties = {
    "Xft.dpi" = osConfig.my.desktop.dpi;
    "Xft.antialias" = 1;
    "Xft.autohint" = 0;
    "Xft.hinting" = 1;
    "Xft.hintstyle" = "slight";
    "Xft.lcdfilter" = "lcddefault";
    "Xft.rgba" = "none";
  };

  xsession.numlock.enable = true;

  programs = {
    claude-code = {
      enable = true;
      package = pkgs-unstable.claude-code;
    };
    codex = {
      enable = true;
      package = pkgs-unstable.codex;
      settings = {
        features.daemon_auto_start = true;
        model_reasoning_effort = "high";
        personality = "pragmatic";
        tui = {
          fullscreen_transcript = true;
          vim_mode_default = true;
          session_picker_view = "dense";
          status_line = [
            "model-with-reasoning"
            "context-remaining"
            "project-root"
            "git-branch"
            "five-hour-limit"
            "weekly-limit"
            "context-window-size"
            "used-tokens"
            "thread-title"
          ];
          keymap.global = {
            select_transcript = [
              "ctrl-o"
              "leader ["
            ];
            copy = "ctrl-alt-o";
          };
        };
      };
    };
    yarn.enable = true;
    anki = {
      enable = false;
      addons = [
        (pkgs.ankiAddons.anki-connect.withConfig {
          config.port = config.my.apps.ankiConnect.port;
        })
        pkgs.ankiAddons.review-heatmap
      ];
      theme = "dark";
      profiles."User 1".sync = {
        username = "mykhailo.sichkaruk@gmail.com";
        keyFile = "${config.home.homeDirectory}/.secrets/anki-sync-key";
        autoSync = true;
        syncMedia = true;
      };
    };
    i3status-rust.enable = true;
    keychain = {
      enable = true;
      keys = [ "bos_class_vm" ];
      extraFlags = [
        "--quiet"
        "--immediate"
      ];
    };
  };

  xdg.mimeApps = {
    enable = true;

    associations.added = {
      "x-scheme-handler/figma" = "figma-linux.desktop";
    };

    defaultApplications = {
      "text/html" = "google-chrome.desktop";
      "x-scheme-handler/http" = "google-chrome.desktop";
      "x-scheme-handler/https" = "google-chrome.desktop";
      "x-scheme-handler/about" = "google-chrome.desktop";
      "x-scheme-handler/unknown" = "google-chrome.desktop";

      "x-scheme-handler/figma" = "figma-linux.desktop";
    };
  };

  services.easyeffects.enable = false;

  services.syncthing = {
    enable = true;
    guiAddress = "127.0.0.1:8384";
    settings.folders."${config.home.homeDirectory}/Sync".id = "laptop_phone";
  };

  # systemd.user.services.languagetool = {
  #   Unit = {
  #     Description = "LanguageTool HTTP server";
  #     Documentation = [ "https://dev.languagetool.org/http-server.html" ];
  #   };
  #
  #   Service = {
  #     ExecStart = "${pkgs.languagetool}/bin/languagetool-http-server --port 8081";
  #     Environment = [ "JAVA_TOOL_OPTIONS=-Xmx2G" ];
  #     Restart = "on-failure";
  #     RestartSec = 5;
  #   };
  #
  #   Install.WantedBy = [ "default.target" ];
  # };
}
