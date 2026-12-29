{ lib, pkgs, ... }:

let
  # The ChatGPT desktop app uses XWayland. Keep file drags on the same backend.
  nautilus = pkgs.symlinkJoin {
    name = "nautilus-xwayland";
    paths = [ pkgs.nautilus ];
    nativeBuildInputs = [ pkgs.makeWrapper ];

    postBuild = ''
      wrapProgram "$out/bin/nautilus" --set GDK_BACKEND x11,wayland

      # A D-Bus launch can start Nautilus before the keyboard shortcut does.
      for service in org.gnome.Nautilus org.freedesktop.FileManager1; do
        original="${pkgs.nautilus}/share/dbus-1/services/$service.service"
        target="$out/share/dbus-1/services/$service.service"
        substitute "$original" "$target.new" \
          --replace-fail "${lib.getExe pkgs.nautilus}" "$out/bin/nautilus"
        mv -fT "$target.new" "$target"
      done
    '';
  };
in
{
  home.packages = [ nautilus ];

  # Nautilus is a GTK4/libadwaita application. Keep the overrides scoped to
  # its root CSS class so other GTK applications retain their own styling.
  xdg.configFile."gtk-4.0/gtk.css" = {
    force = true;
    source = ./nautilus.css;
  };
}
