{ inputs, pkgs, ... }:

{
  imports = [
    ./throne-unstable.nix
    ./zapret.nix
  ];

  disabledModules = [ "programs/throne.nix" ];

  networking = {
    hostName = "desktop-ivan";
    networkmanager = {
      enable = true;
      unmanaged = [ "interface-name:throne-tun" ];
    };
    firewall = {
      checkReversePath = "loose";
      trustedInterfaces = [ "throne-tun" ];
    };
  };

  programs.throne = {
    enable = true;
    tunMode.enable = true;
    package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.throne;
  };
}
