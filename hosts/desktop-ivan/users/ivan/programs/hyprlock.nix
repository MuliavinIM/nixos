{ ... }:

{
  programs.hyprlock = {
    enable = true;
    settings = {
      source = "~/.cache/wal/colors-hyprland.conf";
      general = {
        hide_cursor = false;
        ignore_empty_input = true;
      };

      background = [
        {
          monitor = "";
          color = "$background";
          path = "$wallpaper";
          blur_passes = 3;
        }
      ];

      label = [
        {
          monitor = "";
          text = "$TIME";
          color = "$foreground";
          font_family = "JetBrains Mono";
          font_size = 50;
          position = "0, 130";
          halign = "center";
          valign = "center";
        }
      ];

      input-field = [
        {
          monitor = "";
          size = "260, 55";
          position = "0, 0";
          outline_thickness = 2;
          outer_color = "$color5";
          inner_color = "$background";
          font_color = "$foreground";
          fade_on_empty = false;
          dots_center = true;
          placeholder_text = "";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };
}
