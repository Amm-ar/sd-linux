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
import qs.settings
import qs.extras

// sd-shell: a Mac-style desktop on labwc, written for sd-linux.
ShellRoot {
    // Deploys restart the service: a hot reload left IPC answering "not ready" (no idle lock, no keys).
    settings.watchFiles: false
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
    SettingsWindow {}
    Clipboard {}
    Clean {}
    readonly property bool touch: Touch.device.length >= 0 // starts the touchscreen's gestures
    // The screens' scale, from System Settings › Displays, set at start and on every change.
    Process {
        id: scaler
        command: ["sh", "-c", "for o in $(wlr-randr | awk '/^[^ ]/{print $1}'); do wlr-randr --output \"$o\" --scale \"$1\"; done", "sd-scale",
            String(Settings.data.scale)]
        Component.onCompleted: if (Settings.ready) running = true
    }
    Connections {
        target: Settings
        function onReadyChanged(): void { if (Settings.ready) scaler.running = true }
    }
    Connections {
        target: Settings.data
        function onScaleChanged(): void { scaler.running = false; scaler.running = true }
    }
    Lock {}
    // Idle and sleep, as a Mac: the screen locks after Settings' minutes idle (never at 0) and before sleep.
    Process {
        id: idle
        readonly property string lock: Quickshell.shellDir + "/bin/sd-lock"
        running: true
        command: ["swayidle", "-w"].concat(Settings.data.lockAfter > 0 ? ["timeout", String(Settings.data.lockAfter * 60), idle.lock] : [],
            ["before-sleep", idle.lock, "lock", idle.lock])
        onCommandChanged: { running = false; running = true }
    }
}
