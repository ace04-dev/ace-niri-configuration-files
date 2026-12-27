# ace-niri-configuration-files

Personal **niri** Wayland compositor configuration, keybindings, window rules, Waybar, Quickshell sidebar/widgets, notifications, launcher, and helper scripts.

## Structure

- `.config/niri/config.kdl` — Niri compositor configuration, outputs, startup services, keybindings/system shortcuts, and window rules.
- `.config/waybar/` — Waybar configs (`config.jsonc`, `config-laptop.jsonc`, `config-external.jsonc`), `style.css`, and `scripts/popup.py`.
- `.config/quickshell/` — Quickshell components:
  - `ace-sidebar/` — Custom sidebar (`shell.qml`)
  - `ace-display/` — Display switcher (`shell.qml`)
  - `desktop-widgets/` — Desktop widgets & Cava config
  - `cybercenter-switcher/` — Cybercenter mode switcher
  - `edge-switcher/` — Edge switcher
  - `sliding-drawer/` — Sliding drawer components
- `.config/swaync/` — SwayNotificationCenter config and styling.
- `.config/fuzzel/` — Fuzzel launcher configuration.
- `.local/bin/` — Custom scripts for niri window management, sidebar, OSD, display profiles, Waybar profiles, Wi-Fi menu, power menu, and wallpaper management.
