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
- `.config/kitty/` — Kitty terminal configuration.
- `.config/cava/` — Cava audio visualizer config, shaders, and themes.
- `.config/fastfetch/` — Fastfetch configuration and custom icons.
- `.config/vlc/` — VLC config (`qt-video-autoresize=0` so floating windows keep Niri proportions).
- `.config/Thunar/` — Thunar custom actions (`uca.xml`, including **Set as SwayBG Wallpaper**, **Create Zip**, and **Open Terminal Here**) and shortcuts (`accels.scm`).
- `.local/bin/` — Custom scripts for niri window management, sidebar, OSD, display profiles, Waybar profiles, Wi-Fi menu, power menu, and wallpaper management.
- `.zshrc` — Zsh prompt, aliases, and custom shortcuts (`yt-dlp`, `flutter-new`, `clock`, `lyrics`, etc.).
- `sddm/` — SDDM configuration (`/etc/sddm.conf.d/10-makima-custom.conf`) and custom `Makima-SDDM-Custom` theme (QML layout, `theme.conf`, and background wallpapers).
- `install-packages.sh` — Void Linux (`xbps`) script that checks installed packages, updates existing ones (`xbps-install -Syu`), and installs any missing dependencies.

## Restoring on a Newly Formatted Device

Follow these steps on a fresh Void Linux installation:

### 1. Clone the repository and install required packages

```bash
git clone https://github.com/ace04-dev/ace-niri-configuration-files.git ~/ace-niri-configuration-files
cd ~/ace-niri-configuration-files
./install-packages.sh
```

### 2. Copy user configs, scripts, and `.zshrc` into `$HOME`

```bash
# Optional: back up existing defaults first
mkdir -p ~/.config-backup
cp -r ~/.config/niri ~/.config/waybar ~/.config/kitty ~/.config/Thunar ~/.config-backup/ 2>/dev/null || true
cp ~/.zshrc ~/.config-backup/.zshrc.bak 2>/dev/null || true

# Copy everything into your home directory
mkdir -p ~/.config ~/.local/bin
cp -r .config/* ~/.config/
cp -r .local/bin/* ~/.local/bin/
cp .zshrc ~/.zshrc
```

### 3. Restore SDDM theme and configuration

```bash
sudo mkdir -p /etc/sddm.conf.d /usr/share/sddm/themes
sudo cp sddm/etc/sddm.conf.d/10-makima-custom.conf /etc/sddm.conf.d/
sudo cp -r sddm/themes/Makima-SDDM-Custom /usr/share/sddm/themes/
```

### 4. Make all helper scripts executable

```bash
chmod +x ~/.local/bin/*
chmod +x ~/.config/waybar/scripts/popup.py
chmod +x ~/.config/fastfetch/config.jsonc
```

### 5. Update username paths (only if your new username is not `ace-dev`)

If you formatted with a different username, replace `/home/ace-dev` with your new `$HOME`:

```bash
sed -i "s|/home/ace-dev|$HOME|g" ~/.config/niri/config.kdl ~/.config/Thunar/uca.xml ~/.zshrc
```

### 6. Validate and apply

```bash
# Validate Niri configuration
niri validate

# Apply Zsh shortcuts in your current shell
source ~/.zshrc
```

Log out and log back into your **Niri** session (or run `niri msg action load-config-file` if already inside Niri) so all startup services (`quickshell`, `niri-sidebar`, `niri-float-cascade`, `display-profile-auto`, `swaybg-start`) launch cleanly.
