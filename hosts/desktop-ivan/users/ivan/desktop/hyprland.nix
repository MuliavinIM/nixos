{ pkgs, ... }:

{
  home.packages = [ pkgs.grimblast ];

  services.hyprpolkitagent.enable = true;
  wayland.systemd.target = "hyprland-session.target";

  wayland.windowManager.hyprland = {
    enable = true;
    package = null;
    portalPackage = null;
    configType = "lua";
    systemd.enable = true;
    extraConfig = builtins.readFile ./hyprland.lua;
  };
}
