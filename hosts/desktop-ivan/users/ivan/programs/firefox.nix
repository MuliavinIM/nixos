{ ... }:

{
  programs.firefox = {
    enable = true;
    configPath = ".mozilla/firefox";

    profiles.default = {
      id = 0;
      isDefault = true;

      # Существующий реальный профиль из ~/.mozilla/firefox/profiles.ini.
      path = "b8gg0zcg.default";

      settings = {
        # Стеклянная панель всегда тёмная, независимо от системной GTK-темы.
        "extensions.activeThemeID" = "firefox-compact-dark@mozilla.org";
        "ui.systemUsesDarkTheme" = 1;
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
        "browser.tabs.allow_transparent_browser" = false;
        "widget.transparent-windows" = true;
        "browser.newtabpage.enabled" = false;

        "browser.display.document_color_use" = 1;

        "browser.display.foreground_color" = "#000000";
        "browser.display.foreground_color.dark" = "#FBFBFE";

        "browser.display.background_color" = "#FFFFFF";
        "browser.display.background_color.dark" = "#1C1B22";
      };

      userChrome = ./firefox-chrome.css;

      userContent = ./firefox-content.css;
    };
  };
}
