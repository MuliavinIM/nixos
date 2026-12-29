{
  config,
  lib,
  pkgs,
  ...
}:

let
  zedThemes = builtins.fromJSON (
    builtins.readFile "${pkgs.zed-editor.src}/assets/themes/one/one.json"
  );
  zedOneDark = builtins.head (builtins.filter (theme: theme.name == "One Dark") zedThemes.themes);
  zedPywalBase = pkgs.writeText "zed-pywal-base.json" (
    builtins.toJSON {
      "$schema" = zedThemes."$schema";
      name = "Pywal Glass";
      author = "Zed Industries / pywal16";
      themes = [ (zedOneDark // { name = "Pywal Glass"; }) ];
    }
  );

  firefox = config.programs.firefox;
  firefoxChrome = "${config.home.homeDirectory}/${firefox.profilesPath}/${firefox.profiles.default.path}/chrome";
  vscodePywal = pkgs.callPackage ../programs/vscode-pywal.nix { inherit config; };

  wallpaperApply = pkgs.writeShellApplication {
    name = "wallpaper-apply";
    runtimeInputs = [
      config.programs.rofi.package
      pkgs.coreutils
      pkgs.diffutils
      pkgs.findutils
      pkgs.hyprland
      pkgs.jq
      pkgs.libnotify
      pkgs.mako
      pkgs.pywal16
      pkgs.systemd
      pkgs.util-linux
    ];
    text = ''
      wallpaper_root=${lib.escapeShellArg "${config.home.homeDirectory}/Pictures"}
      config_home=${lib.escapeShellArg config.xdg.configHome}
      cache_home=${lib.escapeShellArg config.xdg.cacheHome}
      state_home=${lib.escapeShellArg config.xdg.stateHome}
      thumbnail_data=${lib.escapeShellArg "${pkgs.gdk-pixbuf}/share"}
      firefox_chrome=${lib.escapeShellArg firefoxChrome}
      zed_theme_base=${lib.escapeShellArg zedPywalBase}
      zed_theme_filter=${lib.escapeShellArg "${./scripts/zed-pywal.jq}"}
      vscode_theme_update=${lib.escapeShellArg (lib.getExe vscodePywal)}
    ''
    + builtins.readFile ./scripts/wallpaper.sh;
  };

  wallpaperPicker = pkgs.writeShellScriptBin "rofi-wallpaper-picker" ''
    exec ${wallpaperApply}/bin/wallpaper-apply --pick
  '';
in
{
  xdg.configFile."wal/templates/colors-rofi-glass.rasi".text = ''
    window {{
      background-color: rgba({background.rgb}, 0.60);
      border-color: rgba({color5.rgb}, 0.35);
    }}
    inputbar {{
      background-color: rgba({foreground.rgb}, 0.14);
      border-color: rgba({color5.rgb}, 0.30);
    }}
  '';

  xdg.configFile."wal/templates/colors-mako".text = ''
    background-color={background}99
    text-color={foreground}FF
    border-color={color5}AA
  '';

  home.packages = [
    pkgs.pywal16
    wallpaperApply
    wallpaperPicker
  ];

  wayland.windowManager.hyprland.extraConfig = ''
    hl.bind("SUPER + W", hl.dsp.exec_cmd(${builtins.toJSON "${wallpaperPicker}/bin/rofi-wallpaper-picker"}))
  '';

  services.hyprpaper = {
    enable = true;
    settings = {
      splash = false;
      ipc = "on";
    };
  };

  home.activation.initializePywal = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${wallpaperApply}/bin/wallpaper-apply --initialize
  '';

  systemd.user.services.wallpaper-restore = {
    Unit = {
      Description = "Restore wallpaper and pywal palette";
      After = [
        config.wayland.systemd.target
        "hyprpaper.service"
      ];
      Requires = [ "hyprpaper.service" ];
      PartOf = [ config.wayland.systemd.target ];
    };

    Service = {
      Type = "oneshot";
      ExecStart = "${wallpaperApply}/bin/wallpaper-apply --restore";
    };

    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
