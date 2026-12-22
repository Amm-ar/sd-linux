import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.settings

// Keyboard: how fast a held key repeats, the input sources, and the shortcuts that matter.
Column {
    id: root
    spacing: 20
    property int rate: 30
    property int delay: 400
    property string layouts: ""
    Process {
        running: true
        command: ["sh", "-c", "sed -n 's/.*<repeatRate>\\([0-9]*\\)<.*/\\1/p;s/.*<repeatDelay>\\([0-9]*\\)<.*/\\1/p' \"$HOME/.config/labwc/rc.xml\"; "
            + "sed -n 's/^XKB_DEFAULT_LAYOUT=//p' \"$HOME/.config/labwc/environment\""]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); root.rate = Number(l[0]) || 30; root.delay = Number(l[1]) || 400; root.layouts = l[2] ?? "" } }
    }
    function set(key: string, value: int): void { Quickshell.execDetached([Quickshell.shellDir + "/bin/sd-labwc-set", key, String(value)]) }
    Group {
        Field { label: "Key repeat rate"
            Slider { from: 10; to: 60; step: 1; value: root.rate; onMoved: v => { root.rate = Math.round(v); settle.restart() } } }
        Field { label: "Delay until repeat"
            Slider { from: 150; to: 800; step: 10; value: 950 - root.delay; onMoved: v => { root.delay = Math.round(950 - v); settle.restart() } } }
        Timer { id: settle; interval: 400; onTriggered: { root.set("repeatRate", root.rate); root.set("repeatDelay", root.delay) } }
    }
    Group {
        title: "Input Sources"
        Field { label: root.layouts.split(",").map(l => ({ us: "U.S.", ara: "Arabic", ar: "Arabic", fr: "French", de: "German" })[l] ?? l).join(", ")
            detail: "Switch with Alt-Shift"; Value { text: root.layouts.split(",").length + " sources" } }
    }
    Group {
        title: "Shortcuts"
        Repeater {
            model: [["Spotlight", "Super-Space"], ["Launchpad", "Super-A"], ["Screenshot of the screen", "Shift-Super-3"],
                ["Screenshot of a part", "Shift-Super-4"], ["Record the screen", "Shift-Super-5"], ["Lock Screen", "Control-Super-Q"],
                ["Close window", "Super-W"], ["Quit", "Super-Q"], ["Switch windows", "Super-Tab"], ["Minimize", "Super-M"]]
            delegate: Field { required property var modelData; label: modelData[0]; Value { text: modelData[1] } }
        }
    }
}
