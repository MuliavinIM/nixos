{ pkgs, ... }:

{
  programs.steam.enable = true;
  # Roslyn in Zed needs the loader for external Linux binaries.
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = [ pkgs.icu ];
}
