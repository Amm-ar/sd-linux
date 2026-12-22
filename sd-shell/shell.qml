//@ pragma UseQApplication
//@ pragma IconTheme WhiteSur
import QtQuick
import Quickshell
import qs.core
import qs.bar
import qs.dock
import qs.desktop
import qs.launchpad
import qs.osd
import qs.notifications
import qs.polkit
import qs.lock

// sd-shell: a Mac-style desktop on labwc, written for sd-linux.
ShellRoot {
    Variants { model: Quickshell.screens; Wallpaper {} }
    Variants { model: Quickshell.screens; MenuBar {} }
    Variants { model: Quickshell.screens; Dock {} }
    Variants { model: Quickshell.screens; Launchpad {} }
    Variants { model: Quickshell.screens; Osd {} }
    Variants { model: Quickshell.screens; Banners {} }
    Variants { model: Quickshell.screens; WallpaperPicker {} }
    Variants { model: Quickshell.screens; ControlCenter {} }
    Variants { model: Quickshell.screens; NotificationCenter {} }
    Auth {}
    Lock {}
}
