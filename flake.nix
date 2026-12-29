{
  description = "Ivan's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    d1rshan-dots = {
      url = "github:d1rshan/dots?rev=31b9ee0e7e9fd7f6fc38a9fb723d04755d5ffa99";
      flake = false;
    };

  };

  outputs =
    inputs@{
      home-manager,
      nixpkgs,
      ...
    }:
    {
      nixosConfigurations = {
        desktop-ivan = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
          };

          system = "x86_64-linux";

          modules = [
            home-manager.nixosModules.home-manager
            ./hosts/desktop-ivan/host.nix
          ];
        };
      };
    };
}
