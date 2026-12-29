{ ... }:

{
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  services = {
    flatpak.enable = true;

    xserver = {
      enable = true;
      xkb = {
        layout = "us,ru";
        options = "grp:alt_shift_toggle";
      };
    };

    displayManager = {
      sddm.enable = true;
      defaultSession = "hyprland";
      autoLogin = {
        enable = true;
        user = "ivan";
      };
    };

    gnome.gnome-keyring.enable = true;

    pulseaudio.enable = false;
    pipewire = {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      pulse.enable = true;
    };

    gvfs.enable = true;
  };

  security = {
    rtkit.enable = true;
    pam.services = {
      hyprlock = { };
      sddm.enableGnomeKeyring = true;
    };
  };
}
