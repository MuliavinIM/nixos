{
  config,
  pkgs,
  ...
}:

let
  audioMixer = pkgs.writeShellApplication {
    name = "rofi-audio-mixer";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.jq
      pkgs.libnotify
      pkgs.pulseaudio
      pkgs.rofi
      pkgs.wireplumber
    ];
    text = builtins.readFile ./scripts/rofi-audio-mixer.sh;
  };

  systemMonitor = pkgs.writeShellApplication {
    name = "waybar-system-panel";
    runtimeInputs = [
      (pkgs.python3.withPackages (ps: [ ps.pygobject3 ]))
      pkgs.hyprland
    ];
    text = ''
      export GI_TYPELIB_PATH="${
        pkgs.lib.makeSearchPath "lib/girepository-1.0" [
          pkgs.gtk3
          pkgs.gtk-layer-shell
          pkgs.gobject-introspection
          pkgs.pango.out
          pkgs.gdk-pixbuf
          pkgs.atk
          pkgs.harfbuzz
        ]
      }"
      exec python3 ${./system-monitor.py} "$@"
    '';
  };
in
{
  dbus.packages = [ pkgs.playerctl ];

  home.packages = [
    pkgs.font-awesome
    pkgs.nerd-fonts.jetbrains-mono
    pkgs.procps
    audioMixer
    systemMonitor
  ];

  programs.waybar = {
    enable = true;
    systemd.enable = true;

    settings.mainBar = {
      layer = "top";
      exclusive = true;
      position = "top";
      margin-top = 9;
      width = 520;
      height = 42;
      reload_style_on_change = true;

      modules-center = [
        "hyprland/workspaces"
        "mpris"
        "clock"
        "pulseaudio"
        "memory"
        "tray"
      ];

      "hyprland/workspaces" = {
        format = "{icon}";
        format-icons = {
          active = "";
          default = "";
          empty = "";
        };
        persistent-workspaces."*" = [
          1
          2
          3
          4
          5
        ];
        tooltip = false;
      };

      mpris = {
        format = "{status_icon}";
        status-icons = {
          playing = "";
          paused = "";
          stopped = "";
        };
        tooltip = false;
      };

      clock = {
        format = "{:%I:%M %p}";
        format-alt = "{:%a, %d %b}";
        tooltip = false;
      };

      pulseaudio = {
        format = "{icon}  {volume}%";
        format-muted = "󰝟";
        format-icons.default = [
          ""
          ""
          ""
        ];
        on-click = "${audioMixer}/bin/rofi-audio-mixer";
        tooltip = false;
      };

      memory = {
        interval = 5;
        format = "󰍛  {used:.1f}G";
        tooltip-format = "Занято: {used:.2f} ГиБ ({percentage}%)\nДоступно: {avail:.2f} ГиБ";
        on-click = "${systemMonitor}/bin/waybar-system-panel";
      };

      tray = {
        icon-size = 16;
        spacing = 6;
        tooltip = false;
      };
    };

    style = ''
      @import "${config.xdg.cacheHome}/wal/colors-waybar.css";
      @import "${./waybar.css}";
    '';
  };
}
