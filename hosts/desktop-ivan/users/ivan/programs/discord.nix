{ lib, pkgs, ... }:

{
  # Discord is installed through Flatpak; native Wayland enables screen sharing.
  home.file.".var/app/com.discordapp.Discord/config/discord-flags.conf".text = ''
    --ozone-platform=wayland
  '';

  # Discord's H.265 decoder still uses hardware with Chromium's decode flag.
  # Disable acceleration through Discord itself, preserving its other settings.
  home.activation.discordSoftwareRendering = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.python3}/bin/python3 - <<'PY'
    import json
    import os
    import shutil
    from pathlib import Path

    settings = Path.home() / ".var/app/com.discordapp.Discord/config/discord/settings.json"
    if settings.exists():
        data = json.loads(settings.read_text())
        if data.get("enableHardwareAcceleration") is not False:
            backup = settings.with_name("settings.json.before-software-rendering")
            if not backup.exists():
                shutil.copy2(settings, backup)
            data["enableHardwareAcceleration"] = False
            temporary = settings.with_name("settings.json.software-rendering.tmp")
            temporary.write_text(json.dumps(data, indent=2) + "\n")
            shutil.copymode(settings, temporary)
            os.replace(temporary, settings)
    PY
  '';

  home.activation.discordWayland = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${pkgs.flatpak}/bin/flatpak override --user --socket=wayland com.discordapp.Discord
  '';
}
