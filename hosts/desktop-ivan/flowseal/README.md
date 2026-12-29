# Flowseal strategies for this NixOS host

Source revision and upstream license are included in SOURCE.json and LICENSE.txt.
The original BAT files are reference material and are never executed.

`../zapret.nix` selects `alt13` or `fake-tls-auto-alt3`. Apply changes with:

```sh
sudo nixos-rebuild switch --flake path:/etc/nixos#desktop-ivan
```

The `.conf` files preserve the first seven profiles of their corresponding BAT
files, in order. Only Windows path variables and line continuation syntax were
converted. `@DATA@` is replaced with the immutable Nix store data directory.
The two optional Game Filter profiles are omitted. The upstream default IP set
is retained (a documentation address, not a downloaded broad IP list). Empty
user list files match a fresh upstream installation. No Windows executables or
drivers are included. Binary `.bin` files are packet payload data.

Linux packet interception uses a dedicated IPv4/IPv6 iptables mangle chain and
NFQUEUE 200. TCP ports match the upstream non-game filter. All outgoing TCP packets on
these ports are queued; nfqws applies the domain and protocol filters. This
avoids depending on nf_conntrack_acct, observed resetting to zero at runtime.
It increases queue traffic compared with limiting processing to six packets. UDP ports
match the upstream non-game filter. Loopback, throne-tun and generated packets
with the zapret mark bypass the queue. Reload/stop removes this chain; initial
activation also removes the exact HTTPS rule from the previous configuration.
TCP timestamps are enabled because these strategies use `ts` fooling.

The service restarts on boot. A successful build or nfqws dry run checks syntax
and assets, not ISP bypass effectiveness. Test videos, Discord messages and
voice with the VPN disabled, then reconnect the VPN before reporting results.
