//@ pragma UseQApplication
//@ pragma IconTheme WhiteSur
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.bar
import qs.dock
import qs.desktop
import qs.launchpad
import qs.osd
import qs.notifications
import qs.polkit
import qs.lock
import qs.spotlight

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
    Variants { model: Quickshell.screens; Spotlight {} }
    Auth {}
    Lock {}
    // Idle and sleep, as a Mac: the screen locks after 5 minutes idle and before sleep (logind's lock asks the same).
    Process {
        running: true
        command: ["swayidle", "-w",
            "timeout", "300", Quickshell.shellDir + "/bin/sd-shell-ipc lock now",
            "before-sleep", Quickshell.shellDir + "/bin/sd-shell-ipc lock now",
            "lock", Quickshell.shellDir + "/bin/sd-shell-ipc lock now"]
    }
}
