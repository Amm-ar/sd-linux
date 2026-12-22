# sd-shell

sd-linux's own desktop shell: a Mac-style desktop on labwc, written from scratch for Quickshell (Debian's `quickshell`
package). It replaces inir and iris, piece by piece; until it covers everything, the labwc login keeps inir.

Run it beside the current shell, on the test display: `SD_SHELL=1 SD_COMPOSITOR=labwc tests/virtual-display.sh start`.

Settings live in `~/.config/sd-shell/settings.json`. Keys and scripts talk to it with `sd-shell/bin/sd-shell-ipc TARGET FUNCTION`
(`launchpad toggle`, `osd volumeUp`, `wallpaper pick`, …).

| Phase | What | State |
|---|---|---|
| 1 | Wallpaper, menu bar (system menu, app name, battery, Wi-Fi, clock), Dock, settings, theme | done |
| 2 | Launchpad (drag to the Dock), desktop icons and menus, wallpaper picker, notification banners, volume/brightness OSD, password prompt | done |
| 3 | Control Center (Wi-Fi, Bluetooth, sound, brightness, media, dark mode), Notification Center, lock screen (password and fingerprint at once) | done |
| 4 | Battery care and fan, modem/SIM/SMS/hotspot, clipboard and screenshots, touch and cleaning mode | next |
| 5 | System Settings, Mac style | |
| 6 | Login screen: a macOS-style SDDM theme (account picture, name, password field, clock, light/dark), the boot splash to match | |
| 7 | Dotfiles and install script; switch the labwc login; remove inir, iris and niri | |
