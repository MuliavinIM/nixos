{ config, lib, ... }:
let
  # Alternative: "fake-tls-auto-alt3". See flowseal/SOURCE.json for provenance.
  strategy = "alt13";
  data = ./flowseal;
  params = builtins.replaceStrings [ "@DATA@" ] [ "${data}" ]
    (builtins.readFile (data + "/${strategy}.conf"));
  queue = toString config.services.zapret.qnum;

  cleanup = ''
    for xt in iptables ip6tables; do
      while "$xt" -w -t mangle -C POSTROUTING -j zapret-flowseal 2>/dev/null; do
        "$xt" -w -t mangle -D POSTROUTING -j zapret-flowseal
      done
      "$xt" -w -t mangle -F zapret-flowseal 2>/dev/null || true
      "$xt" -w -t mangle -X zapret-flowseal 2>/dev/null || true
    done
  '';
in
{
  services.zapret = {
    enable = true;
    configureFirewall = false;
    params = lib.filter (line: line != "") (lib.splitString "\n" params);
  };

  assertions = [ {
    assertion = !config.networking.nftables.enable && config.networking.firewall.enable;
    message = "The Flowseal adaptation requires the NixOS iptables firewall.";
  } ];

  # Both upstream strategies use TCP timestamp fooling on Linux.
  boot.kernel.sysctl."net.ipv4.tcp_timestamps" = 1;
  # Keep accounting available for diagnostics; interception does not depend on it.
  boot.kernelModules = [ "nf_conntrack" ];
  boot.kernel.sysctl."net.netfilter.nf_conntrack_acct" = 1;

  networking.firewall = {
    extraCommands = lib.mkAfter (cleanup + ''
      for xt in iptables ip6tables; do
        # Remove the exact HTTPS rule installed by our previous stock module.
        while "$xt" -w -t mangle -C POSTROUTING -p tcp --dport 443 \
          -m connbytes --connbytes-dir=original --connbytes-mode=packets --connbytes 1:6 \
          -m mark ! --mark 0x40000000/0x40000000 \
          -j NFQUEUE --queue-num ${queue} --queue-bypass 2>/dev/null; do
          "$xt" -w -t mangle -D POSTROUTING -p tcp --dport 443 \
            -m connbytes --connbytes-dir=original --connbytes-mode=packets --connbytes 1:6 \
            -m mark ! --mark 0x40000000/0x40000000 \
            -j NFQUEUE --queue-num ${queue} --queue-bypass
        done

        "$xt" -w -t mangle -N zapret-flowseal
        "$xt" -w -t mangle -A zapret-flowseal -o lo -j RETURN
        "$xt" -w -t mangle -A zapret-flowseal -o throne-tun -j RETURN
        "$xt" -w -t mangle -A zapret-flowseal \
          -m mark --mark 0x40000000/0x40000000 -j RETURN
        "$xt" -w -t mangle -A zapret-flowseal -p tcp \
          -m multiport --dports 80,443,2053,2083,2087,2096,8443 \
          -j NFQUEUE --queue-num ${queue} --queue-bypass
        "$xt" -w -t mangle -A zapret-flowseal -p udp \
          -m multiport --dports 443,19294:19344,50000:50100 \
          -j NFQUEUE --queue-num ${queue} --queue-bypass
        "$xt" -w -t mangle -A POSTROUTING -j zapret-flowseal
      done
    '');
    extraStopCommands = lib.mkAfter cleanup;
  };
}
