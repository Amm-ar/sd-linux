#!/bin/bash
# sd-linux's Mac desktop, for the user who runs this: labwc with sd-shell, its fonts, cursor, icons, terminal, apps'
# light and dark, and the login screen. Asks for sudo once (packages, the login screen). Safe to run again: it updates.
#   ./install.sh            everything
#   ./install.sh --no-apt   skip the packages (already there)
#   ./install.sh --no-login leave the login screen as it is
set -euo pipefail
here=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
config=${XDG_CONFIG_HOME:-$HOME/.config}; data=${XDG_DATA_HOME:-$HOME/.local/share}
say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
[ "$(id -u)" != 0 ] || { echo "run it as yourself, not root: it asks for sudo when it needs it" >&2; exit 1; }

# 1. Packages: the compositor, the shell's runtime and the tools it calls
case " $* " in *" --no-apt "*) apt=no ;; *) apt=yes ;; esac
case " $* " in *" --no-login "*) login=no ;; *) login=yes ;; esac
if [ "$apt" = yes ]; then
    say "Packages"
    want=(labwc quickshell wlr-randr swayidle grim slurp wl-clipboard cliphist tesseract-ocr wf-recorder brightnessctl
          network-manager modemmanager bluez power-profiles-daemon libnotify-bin xdg-utils desktop-base fish kitty ghostty
          python3 python3-pil curl git sddm fonts-jetbrains-mono gnome-keyring)
    have=()
    for p in "${want[@]}"; do apt-cache show "$p" >/dev/null 2>&1 && have+=("$p") || echo "  (no package $p here: skipped)"; done
    sudo apt-get install -y "${have[@]}"
fi

# 2. sd-shell itself, its commands and its service
say "sd-shell"
mkdir -p "$data/sd-shell" "$HOME/.local/bin" "$config/systemd/user" "$config/sd-shell"
rsync -a --delete --exclude dots --exclude sddm/sd-mac/background.jpg "$here/" "$data/sd-shell/"
for b in "$data"/sd-shell/bin/*; do ln -sfn "$b" "$HOME/.local/bin/$(basename "$b")"; done
install -m 644 "$here/sd-shell.service" "$config/systemd/user/sd-shell.service"
install -m 644 "$here/dots/labwc-session.target" "$config/systemd/user/labwc-session.target"
systemctl --user daemon-reload 2>/dev/null || true
# a first wallpaper, when none is set yet
if [ ! -f "$config/sd-shell/settings.json" ]; then
    first=$(ls /usr/share/backgrounds/*/* /usr/share/desktop-base/active-theme/wallpaper/contents/images/*.png 2>/dev/null | head -n1 || true)
    printf '{\n  "wallpaper": "%s"\n}\n' "${first:-}" > "$config/sd-shell/settings.json"
fi

# 3. The labwc session: keys, environment, autostart, title bars with traffic lights (a file you changed is kept)
say "labwc session"
mkdir -p "$config/labwc" "$data/themes"
for f in rc.xml environment autostart shutdown; do
    dest="$config/labwc/$f"
    if [ -f "$dest" ] && ! cmp -s "$here/dots/labwc/$f" "$dest" && ! grep -q 'sd-linux' "$dest"; then
        install -m 644 "$here/dots/labwc/$f" "$dest.new"; echo "  kept your $f; ours is $f.new"
    else
        install -m 644 "$here/dots/labwc/$f" "$dest"
    fi
done
cp "$config/labwc/rc.xml" "$config/labwc/rc.xml.sd"
for t in sd-mac-dark sd-mac-light; do rm -rf "$data/themes/$t"; cp -r "$here/dots/labwc/themes/$t" "$data/themes/$t"; done
[ -L "$data/themes/sd-mac" ] || { rm -rf "$data/themes/sd-mac"; ln -s sd-mac-light "$data/themes/sd-mac"; }

# 4. Fonts, cursor and icons: Inter and IBM Plex Sans Arabic for SF, the macOS cursor, WhiteSur's icons
say "Fonts, cursor, icons"
"$here/bin/sd-fonts"
if [ ! -d "$data/icons/macOS" ]; then
    tmp=$(mktemp -d); curl -fsSL -o "$tmp/c.tar.xz" https://github.com/ful1e5/apple_cursor/releases/latest/download/macOS.tar.xz \
        && mkdir -p "$data/icons" && tar -xJf "$tmp/c.tar.xz" -C "$data/icons" macOS macOS-White || echo "  cursor: download failed, try again later"
    rm -rf "$tmp"
fi
command -v gsettings >/dev/null && { gsettings set org.gnome.desktop.interface cursor-theme macOS; gsettings set org.gnome.desktop.interface cursor-size 24; }
if [ ! -d "$data/icons/WhiteSur-light" ]; then
    tmp=$(mktemp -d)
    if git clone -q --depth 1 https://github.com/vinceliuice/WhiteSur-icon-theme "$tmp/w"; then
        (cd "$tmp/w" && ./install.sh -d "$data/icons" >/dev/null) || echo "  icons: their installer failed"
    else echo "  icons: download failed, try again later"; fi
    rm -rf "$tmp"
fi

# GTK 3's look in light and dark (adw-gtk3, not a Debian package): from its releases, when missing
if [ ! -d "$data/themes/adw-gtk3" ]; then
    tmp=$(mktemp -d)
    url=$(curl -fsSL https://api.github.com/repos/lassekongo83/adw-gtk3/releases/latest | python3 -c "import json,sys; print(next(a['browser_download_url'] for a in json.load(sys.stdin)['assets'] if a['name'].endswith('.tar.xz')))" 2>/dev/null || true)
    [ -n "$url" ] && curl -fsSL -o "$tmp/a.tar.xz" "$url" && tar -xJf "$tmp/a.tar.xz" -C "$data/themes" || echo "  adw-gtk3: download failed; GTK 3 apps keep Adwaita"
    rm -rf "$tmp"
fi

# 5. Terminals and apps: Ghostty and kitty as macOS Terminal, light and dark for GTK, Qt, VS Code and the title bars
say "Terminal and apps"
mkdir -p "$config/ghostty"
[ -f "$config/ghostty/config" ] || cp -r "$here/dots/ghostty/." "$config/ghostty/"
mkdir -p "$config/ghostty/themes"; cp "$here"/dots/ghostty/themes/* "$config/ghostty/themes/"
# terminals keep their own colours: inir's wallpaper colours, printed by the shells, are turned off
for rc in "$config/fish/config.fish" "$HOME/.bashrc"; do
    [ -f "$rc" ] && grep -q '^[^#]*cat .*generated/terminal/sequences.txt' "$rc" && sed -i 's|^\([^#]*\)cat \(.*generated/terminal/sequences.txt\)|\1: # sd-linux: \2|' "$rc"
done
"$here/bin/sd-appearance" "$(python3 -c "import json,sys; print('dark' if json.load(open(sys.argv[1])).get('scheme') == 'dark' else 'light')" "$config/sd-shell/settings.json" 2>/dev/null || echo light)"

# 6. The login screen (SDDM), its background the wallpaper
say "Login screen"
wall=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1])).get('wallpaper', ''))" "$config/sd-shell/settings.json" 2>/dev/null || true)
[ -f "$wall" ] && cp "$wall" "$data/sd-shell/sddm/sd-mac/background.jpg"
# Root runs a root-owned copy, never the file in the user's folders (what the user can change must not become root).
if [ "$login" = yes ]; then
    sudo sh -c 'set -e; d=$(mktemp -d); trap "rm -rf \"$d\"" EXIT; cp -r "$1/." "$d/"; chown -R root:root "$d"; chmod -R go-w "$d"; "$d/bin/sd-install-login" "$2"' sd "$data/sd-shell" "$USER"
else echo "  skipped"; fi

say "Done. Log out and choose labwc on the login screen."
