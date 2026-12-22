import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.settings

// Trackpad: tap to click and the scroll direction, as labwc applies them.
Column {
    id: root
    spacing: 20
    property bool tap: true
    property bool natural: false
    Process {
        running: true
        command: ["sh", "-c", "sed -n 's/.*<tap>\\(yes\\|no\\)<.*/\\1/p;s/.*<naturalScroll>\\(yes\\|no\\)<.*/\\1/p' \"$HOME/.config/labwc/rc.xml\""]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); root.tap = l[0] !== "no"; root.natural = l[1] === "yes" } }
    }
    function set(key: string, on: bool): void { Quickshell.execDetached([Quickshell.shellDir + "/bin/sd-labwc-set", key, on ? "yes" : "no"]) }
    Group {
        title: "Point & Click"
        Field { label: "Tap to click"; detail: "Tap with one finger"; Switch { on: root.tap; onToggled: v => { root.tap = v; root.set("tap", v) } } }
    }
    Group {
        title: "Scroll & Zoom"
        Field { label: "Natural scrolling"; detail: "Content follows your fingers"; Switch { on: root.natural; onToggled: v => { root.natural = v; root.set("naturalScroll", v) } } }
    }
}
