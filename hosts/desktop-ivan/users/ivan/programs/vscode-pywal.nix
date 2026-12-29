{
  config,
  fetchzip,
  lib,
  nodejs,
  writeShellApplication,
  writeText,
}:

let
  jsoncParser = fetchzip {
    url = "https://registry.npmjs.org/jsonc-parser/-/jsonc-parser-3.3.1.tgz";
    hash = "sha256-eZb4Epz0UsTTaSstqBl46Sy/KRyKaJ+vBUJ92/6wsZY=";
  };

  settings = writeText "vscode-settings.json" (
    builtins.toJSON {
      "editor.fontFamily" = "'JetBrains Mono', monospace";
      "editor.fontSize" = 14;
      "editor.mouseWheelZoom" = true;
      "editor.minimap.enabled" = false;
      "editor.overviewRulerBorder" = false;
      "editor.scrollbar.verticalScrollbarSize" = 8;
      "editor.scrollbar.horizontalScrollbarSize" = 8;
      "editor.renderLineHighlight" = "line";
      "terminal.integrated.fontFamily" = "JetBrains Mono";
      "terminal.integrated.fontSize" = 13;
      "files.autoSave" = "afterDelay";
      "files.autoSaveDelay" = 1000;
      "window.titleBarStyle" = "custom";
      "window.menuBarVisibility" = "toggle";
      "window.commandCenter" = false;
      "workbench.sideBar.location" = "left";
      "workbench.activityBar.location" = "top";
      "workbench.editor.tabSizing" = "shrink";
      "workbench.editor.showIcons" = true;
      "workbench.tree.indent" = 16;
      "workbench.tree.renderIndentGuides" = "onHover";
      "workbench.colorTheme" = "Dark Modern";
      "breadcrumbs.enabled" = false;
      "editor.tokenColorCustomizations" = {
        comments = "#5c6370";
        strings = "#98c379";
        keywords = "#c678dd";
        numbers = "#d19a66";
        functions = "#61afef";
        types = "#e5c07b";
        variables = "#e06c75";
      };
    }
  );
in
writeShellApplication {
  name = "vscode-pywal";
  runtimeInputs = [ nodejs ];
  text = ''
    defaults=()
    if [[ "''${1:-}" == --initialize ]]; then
      defaults+=(${lib.escapeShellArg settings})
    fi
    exec node ${./vscode-pywal.cjs} ${jsoncParser} \
      ${lib.escapeShellArg "${config.xdg.cacheHome}/wal/colors.json"} \
      ${lib.escapeShellArg "${config.xdg.configHome}/Code/User/settings.json"} \
      "''${defaults[@]}"
  '';
}
