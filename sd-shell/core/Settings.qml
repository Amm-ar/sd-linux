pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// sd-shell's own settings, in ~/.config/sd-shell/settings.json: the file is the truth, read on change, written on change.
Singleton {
    id: root
    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/sd-shell"
    property alias data: adapter
    readonly property bool ready: file.loaded

    FileView {
        id: file
        path: root.dir + "/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        // A first start writes the defaults.
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter() }
        JsonAdapter {
            id: adapter
            property string scheme: "light" // "light", "dark" or "auto" (follows the time of day)
            property string wallpaper: ""
            property list<string> pinned: ["org.gnome.Nautilus", "kitty", "firefox-esr"]
            property real scale: 1.25
            property int dockIconSize: 44
            property int dockGap: 3
            property bool clock24: true
            property bool fanQuiet: false
            property int lockAfter: 5 // minutes idle before the screen locks; 0 never
            property bool desktopIcons: true
            property bool batteryPercent: true
            property string userName: ""
            property string accent: "blue"
            property bool dockDots: true
            property bool terminalSwapped: false
        }
    }
}
