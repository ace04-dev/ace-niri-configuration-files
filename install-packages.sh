#!/usr/bin/env bash
# Install and update all Void Linux (xbps) packages required by ace-niri-configuration-files.
# Usage: ./install-packages.sh

set -euo pipefail

PACKAGES=(
    # Wayland compositor & desktop shell
    niri
    sddm
    qt5-graphicaleffects
    qt5-quickcontrols2
    qt5-svg
    quickshell
    Waybar
    SwayNotificationCenter
    fuzzel
    swaybg

    # Terminal, shell & system utilities
    kitty
    zsh
    Thunar
    zip
    fastfetch
    cava
    tty-clock
    python3
    python3-gobject
    python3-dbus
    dotool

    # Audio, brightness & media
    pipewire
    wireplumber
    pulseaudio-utils
    pavucontrol
    brightnessctl
    vlc
    yt-dlp
)

echo "==> Syncing xbps repositories and updating installed packages..."
sudo xbps-install -Syu

missing=()
installed=()

for pkg in "${PACKAGES[@]}"; do
    if xbps-query "$pkg" >/dev/null 2>&1; then
        installed+=("$pkg")
    else
        missing+=("$pkg")
    fi
done

echo ""
echo "Already installed (${#installed[@]}): ${installed[*]:-none}"

if [ "${#missing[@]}" -gt 0 ]; then
    echo "Missing (${#missing[@]}): ${missing[*]}"
    echo "==> Installing missing packages..."
    sudo xbps-install -y "${missing[@]}"
else
    echo "All required packages are already installed and up to date!"
fi
