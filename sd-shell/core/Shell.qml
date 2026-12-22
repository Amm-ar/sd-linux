pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// What is open, and the commands keys and scripts send: sd-shell-ipc TARGET FUNCTION [ARG].
Singleton {
    id: root
    // Apps follow light and dark: GTK, Firefox, Qt, labwc's title bars and kitty (bin/sd-appearance).
    readonly property bool dark: Theme.dark
    onDarkChanged: root.applyAppearance()
    function applyAppearance(): void { Quickshell.execDetached([Quickshell.shellDir + "/bin/sd-appearance", root.dark ? "dark" : "light"]) }
    // Once at start too: apps started meanwhile, or a scheme changed while the shell was away, get the right one.
    Component.onCompleted: Qt.callLater(root.applyAppearance)
    // Brings up the touchscreen's gestures (core/Touch.qml) with the shell.
    readonly property string touchscreen: Touch.device
    // Ghostty installed: it takes kitty's place in the Dock, once.
    readonly property bool ghostty: Apps.byId["com.mitchellh.ghostty"] !== undefined
    onGhosttyChanged: if (root.ghostty && Settings.ready && !Settings.data.terminalSwapped) {
        Settings.data.pinned = Array.from(Settings.data.pinned).map(p => String(p).toLowerCase() === "kitty" ? "com.mitchellh.ghostty" : String(p))
        Settings.data.terminalSwapped = true
    }
    property bool spotlightOpen: false
    property bool settingsOpen: false
    property string settingsPane: "general"
    function openSettings(pane: string): void { root.settingsPane = pane || root.settingsPane; root.settingsOpen = true; root.settingsRaise++ }
    property int settingsRaise: 0
    property bool controlCenterOpen: false
    property bool notificationCenterOpen: false
    // The menu open (its key: "system", "battery", "network", "dock:<app>", "desk", "file:<path>"), "" when none:
    // one at a time, as a Mac's; it closes Control Center and Notification Center too.
    property string menu: ""
    function toggleMenu(key: string): void {
        root.menu = root.menu === key ? "" : key
        if (root.menu) { root.controlCenterOpen = false; root.notificationCenterOpen = false }
    }
    // One panel from the menu bar at a time.
    function openOnly(which: string): void {
        root.menu = ""
        root.controlCenterOpen = which === "control" ? !root.controlCenterOpen : false
        root.notificationCenterOpen = which === "notifications" ? !root.notificationCenterOpen : false
    }
    property bool launchpadOpen: false
    property bool wallpaperPickerOpen: false
    // An app carried from Launchpad over the Dock: { appId, x, done } (Dock.takeIncoming), null when it leaves.
    property var dockIncoming: null
    // What the OSD shows: "volume", "mute", "brightness" or ""; it hides itself.
    property string osd: ""
    property int osdPing: 0
    function showOsd(kind: string): void { root.osd = kind; root.osdPing++ }

    IpcHandler {
        target: "spotlight"
        function toggle(): void { root.spotlightOpen = !root.spotlightOpen }
    }
    IpcHandler {
        target: "settings"
        function open(): void { root.openSettings("") }
        function about(): void { root.openSettings("general") }
        function pane(id: string): void { root.openSettings(id) }
    }
    IpcHandler {
        target: "launchpad"
        function toggle(): void { root.launchpadOpen = !root.launchpadOpen }
        function open(): void { root.launchpadOpen = true }
        function close(): void { root.launchpadOpen = false }
    }
    IpcHandler {
        target: "osd"
        function volumeUp(): void { Quickshell.execDetached(["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", "5%+"]); root.showOsd("volume") }
        function volumeDown(): void { Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "5%-"]); root.showOsd("volume") }
        function mute(): void { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]); root.showOsd("volume") }
        function micMute(): void { Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]); root.showOsd("mic") }
        function brightnessUp(): void { Quickshell.execDetached(["brightnessctl", "-q", "set", "5%+"]); root.showOsd("brightness") }
        function brightnessDown(): void { Quickshell.execDetached(["brightnessctl", "-q", "-n", "1", "set", "5%-"]); root.showOsd("brightness") }
    }
    IpcHandler {
        target: "apps"
        /// Open an app by its desktop id (kitty, firefox-esr, …), in its own scope as the Dock opens it
        function launch(id: string): void { Apps.launch(id) }
    }
    IpcHandler {
        target: "media"
        function playPause(): void { root.player()?.togglePlaying() }
        function next(): void { root.player()?.next() }
        function previous(): void { root.player()?.previous() }
    }
    function player(): var { return Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null }
    IpcHandler {
        target: "wallpaper"
        function pick(): void { root.wallpaperPickerOpen = true }
        function set(path: string): void { Settings.data.wallpaper = path }
    }
}
