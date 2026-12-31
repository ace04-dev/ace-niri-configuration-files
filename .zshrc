# Lines configured by zsh-newuser-install
HISTFILE=~/.histfile
HISTSIZE=1000
SAVEHIST=1000
# End of lines configured by zsh-newuser-install
# The following lines were added by compinstall
zstyle :compinstall filename '/home/ace-dev/.zshrc'

autoload -Uz compinit
compinit
# End of lines added by compinstall

shutdown() {
    loginctl poweroff
}

reboot() {
    loginctl reboot
}

PROMPT='%F{green} %F{white}%n@%m %F{cyan}%1~%F{white} $ %f'

export PATH="$HOME/.local/bin:$PATH"


alias clock='tty-clock -c -s -b -C 2'
export PATH="$HOME/.local/bin:$PATH"

# yt-dlp shortcuts
yt-dlp() {
    case "$1" in
        mp3)
            shift
            "/usr/bin/yt-dlp" --no-playlist                 -f "bestaudio/best"                 -x --audio-format mp3                 --audio-quality 0                 --embed-metadata                 -o "$HOME/Music/%(title)s.%(ext)s" "$@"
            ;;
        mp4)
            shift
            "/usr/bin/yt-dlp" --no-playlist                 -f "bestvideo*+bestaudio/best"                 --merge-output-format mp4                 --embed-metadata                 -o "$HOME/Videos/%(title)s.%(ext)s" "$@"
            ;;
        *)
            echo 'Usage: yt-dlp mp3 "URL" or yt-dlp mp4 "URL"'
            return 1
            ;;
    esac
}
export PATH="$HOME/.local/bin/carbonyl:$PATH"
export PATH="$HOME/.cargo/bin:$PATH"
alias lyrics='command lyrics --offset-ms -700 --whole-lines'

# Fastfetch with enlarged Pac-Man and ghost icons
# Fastfetch on interactive terminal startup
if [[ -o interactive ]]; then
    fastfetch
fi

# Flutter SDK
export PATH="$HOME/development/flutter/bin:$PATH"

export ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

# Create and open a new Flutter application
flutter-new() {
    if [[ -z "$1" ]]; then
        echo "Usage: flutter-new project_name"
        return 2
    fi

    flutter create "$1" && code "$1"
}


# Colored directory listings
alias ls='ls --color=auto'
alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
export PATH="$HOME/.local/share/npm/bin:$PATH"
alias adb-internet="cd ~/gnirehtet/gnirehtet-rust-linux64 && ./gnirehtet run"
export CHROME_EXECUTABLE=/usr/bin/chromium
export PATH="$PATH:$HOME/go/bin"


# Added by Antigravity CLI installer
export PATH="/home/ace-dev/.local/bin:$PATH"
