# sd-shell

sd-linux's own desktop: a macOS-style desktop (Sonoma, before Liquid Glass) on the labwc compositor, written from
scratch for Quickshell (Debian's `quickshell` package). It replaces inir and iris. Since 2026-12-22 the labwc login runs
it (`sd-shell.service`); `sd-use inir` goes back to the old shell and its keys, `sd-use sd` returns.

## Install

    ./install.sh          # packages, sd-shell, the labwc session, fonts, cursor, icons, terminals, apps' light and dark,
                          # and the login screen; asks for sudo once. Safe to run again: it updates.

Then log out and choose **labwc** on the login screen.

## What it is

| Part | What it does |
|---|---|
| Menu bar | The system menu (Debian's swirl: About, System Settings, Sleep, Restart, Shut Down, Lock, Log Out), the app in front, menu extras (tray icons), battery menu, Wi-Fi menu, Control Center, the clock (Notification Center) |
| Dock | Pinned and open apps, Launchpad first; bounce on opening, name on hover, right-click for windows, Keep in Dock, Quit |
| Launchpad | Every app on pages of 7 × 5, search, drag an app onto the Dock to keep it there |
| Spotlight | Apps, System Settings panes, files in the home folder, sums, the web |
| Control Center | Wi-Fi, Bluetooth, Do Not Disturb, Dark Mode, Display and Sound, Now Playing |
| Notification Center | Today's month, the notifications; banners at the top right |
| App switcher | Super-Tab or Alt-Tab, the open apps' icons, latest first |
| System Settings | Wi-Fi, Bluetooth, Network (mobile data, SIM messages), Notifications, Sound, General, Appearance (light, dark, auto, accent), Desktop & Dock, Displays (brightness, scale), Wallpaper, Battery (charge limit, Low Power Mode, quiet fan), Lock Screen, Users & Groups, Keyboard, Trackpad |
| Desktop | `~/Desktop` as icons, its menu (New Folder, Change Wallpaper, Sort By) |
| Lock screen | The fingerprint and the password at once; locks when idle and before sleep |
| Also | Volume and brightness panel, the password prompt for system changes, clipboard history, screenshots to the Desktop, cleaning mode, touchscreen gestures |
| Login | The `sd-mac` SDDM theme (`sddm/`, installed by `bin/sd-install-login` as root) |

Look: Apple's system colours in light and dark (`core/Theme.qml`), Inter and IBM Plex Sans Arabic for SF
(`bin/sd-fonts`), the macOS cursor, WhiteSur's icons, traffic-light title bars (`dots/labwc/themes`). Apps follow light
and dark through `bin/sd-appearance`: GTK and Firefox, Qt, VS Code, kitty and Ghostty (macOS Terminal's colours), and
labwc's title bars.

## Keys

| Keys | |
|---|---|
| Super-Space | Spotlight |
| Super-A | Launchpad |
| Super-Tab, Alt-Tab | App switcher |
| Super-V | Clipboard history |
| Shift-Super-3 / 4 / 5 | Screenshot of the screen / of a part / record a part (to the Desktop) |
| Shift-Super-X | Copy the text in a part of the screen |
| Control-Super-Q | Lock |
| Super-T, Super-Return | Terminal (Ghostty, else kitty) |
| Super-Q / W / M / F | Quit / close / minimize / zoom |
| Super-Alt-C | Cleaning mode (hold both Control keys to stop) |

## Working on it

Settings live in `~/.config/sd-shell/settings.json`. Keys and scripts talk to it with
`sd-shell-ipc TARGET FUNCTION` (`launchpad toggle`, `spotlight toggle`, `osd volumeUp`, `lock now`, `settings pane wifi`,
`apps launch kitty`, …; `qs -p ~/.local/share/sd-shell ipc show` lists them).

Test on a display of its own, never the live one: `SD_SHELL=1 SD_COMPOSITOR=labwc ../tests/virtual-display.sh start`.
Deploy: `rsync -a --delete --exclude dots --exclude sddm/sd-mac/background.jpg ./ ~/.local/share/sd-shell/ &&
systemctl --user restart sd-shell.service` (it does not reload itself: a hot reload once left IPC dead).

| Phase | What | State |
|---|---|---|
| 1–3 | Menu bar, Dock, Launchpad, Spotlight, Control Center, Notification Center, lock screen, desktop, OSD, polkit | done |
| 4 | Battery care and fan, mobile data and SIM messages, clipboard, screenshots, touch, cleaning mode, tray, switcher | done |
| 5 | System Settings | done |
| 6 | Login screen | done |
| 7 | Installer, then removing inir, iris and niri once sd-shell has been lived with | installer done; removal waits |
