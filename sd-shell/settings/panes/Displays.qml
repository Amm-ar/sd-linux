import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.settings

// Displays: brightness and how large everything looks (the screen's scale).
Column {
    id: root
    spacing: 20
    property real brightness: 0.5
    Process {
        running: true
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { onStreamFinished: root.brightness = Number((text.split(",")[3] ?? "50").replace("%", "")) / 100 }
    }
    Group {
        title: "Built-in Display"
        Field { label: "Brightness"
            Slider { value: root.brightness
                onMoved: v => { root.brightness = v; Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(v * 100)) + "%"]) } } }
        Field {
            label: "Resolution"
            detail: "Larger text, or more space"
            Choice {
                choices: [{ label: "More Space", value: 1 }, { label: "Default", value: 1.25 }, { label: "Larger", value: 1.5 }, { label: "Largest", value: 1.75 }]
                value: Settings.data.scale
                onChosen: v => Settings.data.scale = v
            }
        }
    }
}
