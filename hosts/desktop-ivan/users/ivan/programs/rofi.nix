{
  config,
  inputs,
  pkgs,
  ...
}:

let
  clipboardPicker = pkgs.writeShellApplication {
    name = "rofi-clipboard";
    runtimeInputs = [
      pkgs.cliphist
      pkgs.coreutils
      pkgs.file
      pkgs.gawk
      pkgs.gnused
      pkgs.libnotify
      pkgs.rofi
      pkgs.wl-clipboard
    ];
    text = builtins.readFile "${inputs.d1rshan-dots}/.config/rofi/scripts/clipboard.sh";
  };

  powerMenu = pkgs.writeShellApplication {
    name = "rofi-power-menu";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.hyprlock
      pkgs.libnotify
      pkgs.rofi
      pkgs.systemd
    ];
    text = builtins.readFile "${inputs.d1rshan-dots}/.config/rofi/scripts/power-menu.sh";
  };
in
{
  programs.rofi = {
    enable = true;
    package = pkgs.rofi;
    theme = "~/.config/rofi/themes/glass.rasi";

    settings = {
      modes = [ "drun" ];
      show-icons = true;
      sidebar-mode = false;
      display-drun = "";
    };
  };

  xdg.configFile = {
    "rofi/themes/glass.rasi".text =
      (builtins.readFile "${inputs.d1rshan-dots}/.config/rofi/themes/glass.rasi")
      + ''
        @import "~/.cache/wal/colors-rofi-glass.rasi"
      '';
    "rofi/themes/power-menu.rasi".text =
      (builtins.readFile "${inputs.d1rshan-dots}/.config/rofi/themes/power-menu.rasi")
      + ''
        @import "~/.cache/wal/colors-rofi-glass.rasi"
      '';
    "rofi/themes/wallpaper-grid.rasi".text =
      (builtins.readFile "${inputs.d1rshan-dots}/.config/rofi/themes/wallpaper-grid.rasi")
      + ''
        @import "~/.cache/wal/colors-rofi-glass.rasi"
      '';
  };

  home.packages = [
    clipboardPicker
    powerMenu
  ];

  systemd.user.services.cliphist = {
    Unit = {
      Description = "Clipboard history watcher";
      ConditionEnvironment = "WAYLAND_DISPLAY";
      After = [ config.wayland.systemd.target ];
      PartOf = [ config.wayland.systemd.target ];
    };

    Service = {
      ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --watch ${pkgs.cliphist}/bin/cliphist -max-items 5 store";
      Restart = "on-failure";
      RestartSec = 2;
    };

    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
