{ pkgs, ... }:

{
  programs.zed-editor = {
    enable = true;
    mutableUserSettings = false;

    extraPackages = [
      pkgs.nixd
      pkgs.nixfmt
    ];

    extensions = [ "csharp" ];

    userSettings = {
      base_keymap = "VSCode";

      # C# IntelliSense
      show_completions_on_input = true;
      show_completion_documentation = true;

      inlay_hints = {
        enabled = true;
        show_type_hints = true;
        show_parameter_hints = true;
      };

      languages.Nix.language_servers = [ "nixd" ];
      languages.CSharp.language_servers = [
        "roslyn"
        "..."
      ];

      lsp.roslyn.settings."csharp|inlay_hints" = {
        dotnet_enable_inlay_hints_for_parameters = true;
        csharp_enable_inlay_hints_for_types = true;
        csharp_enable_inlay_hints_for_implicit_variable_types = true;
      };

      ui_font_family = "JetBrains Mono";
      ui_font_size = 16;

      buffer_font_family = "JetBrains Mono";
      buffer_font_size = 14;

      mouse_wheel_zoom = true;

      autosave.after_delay.milliseconds = 1000;

      project_panel.dock = "left";
      agent.dock = "left";

      agent_servers.codex-acp = {
        type = "registry";
      };

      terminal = {
        font_family = "JetBrains Mono";
        font_size = 13;
      };

      theme = "Pywal Glass";
    };
  };
}
