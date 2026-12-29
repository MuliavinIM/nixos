{ inputs, ... }:

{
  imports = [
    ./hardware.nix
    ./settings.nix
    ./zram.nix
    ./networking.nix
    ./remote-desktop.nix
    ./desktop.nix
    ./packages.nix
  ];

  users.users.ivan = {
    isNormalUser = true;
    description = "Ivan";
    extraGroups = [
      "networkmanager"
      "wheel"
    ];
  };

  home-manager = {
    extraSpecialArgs = {
      inherit inputs;
    };

    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";

    users.ivan = import ./users/ivan/home.nix;
  };
}
