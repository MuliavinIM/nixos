{ pkgs, ... }:

{
  imports = [
    ./desktop/cursor.nix
    ./desktop/hyprland.nix
    ./desktop/mako.nix
    ./desktop/wallpaper.nix
    ./desktop/waybar.nix

    ./programs/firefox.nix
    ./programs/discord.nix
    ./programs/git.nix
    ./programs/hyprlock.nix
    ./programs/nautilus.nix
    ./programs/python.nix
    ./programs/rofi.nix
    ./programs/telegram.nix
    ./programs/kitty.nix
    ./programs/zed.nix
    ./programs/vscode.nix
  ];

  home = {
    username = "ivan";
    homeDirectory = "/home/ivan";
    stateVersion = "26.05";
    packages = [ pkgs.jetbrains-mono ];
  };

  fonts.fontconfig.enable = true;
  xdg.enable = true;
  xdg.mime.enable = false;

  manual.manpages.enable = false;
  programs.man.enable = false;
}
