{ config, ... }:

{
  services.tailscale = {
    enable = true;
    # Allow direct encrypted connections, including through NAT.
    openFirewall = true;
  };

  services.sunshine = {
    enable = true;
    autoStart = true;
    openFirewall = false;
    capSysAdmin = false;
    settings = {
      sunshine_name = config.networking.hostName;
      capture = "wlr";
      output_name = "1"; # Samsung DP-3 in the current Hyprland session.
      # The stock NixOS package lacks CUDA support.
      encoder = "software";
      origin_web_ui_allowed = "pc";
      upnp = "disabled";
      address_family = "ipv4";
    };
    applications.apps = [
      { name = "Desktop"; image-path = "desktop.png"; }
    ];
  };

  # Add the PC by its Tailscale IPv4. No LAN discovery or web UI port.
  services.avahi.enable = false;
  networking.firewall.interfaces.tailscale0 = {
    allowedTCPPorts = [ 47984 47989 48010 ];
    allowedUDPPorts = [ 47998 47999 48000 48002 48010 ];
  };

  # The existing network configuration trusts throne-tun for all ports.
  # Exclude incoming Sunshine connections from that exception.
  networking.firewall.extraCommands = ''
    iptables -w -I nixos-fw -i throne-tun -p tcp -m multiport --dports 47984,47989,47990,48010 -m conntrack --ctstate NEW -j DROP
    iptables -w -I nixos-fw -i throne-tun -p udp -m multiport --dports 47998,47999,48000,48002,48010 -m conntrack --ctstate NEW -j DROP
  '';
}
