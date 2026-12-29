{ pkgs, ... }:

{
  programs.uv = {
    enable = true;
    settings = {
      python-downloads = "never";
      python-preference = "only-system";
    };
  };

  home.packages = [ pkgs.python314 ];
}
