import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Cleaning mode: keyboard, trackpad and touchscreen do nothing for two minutes, to wipe them (bin/sd-clean holds them, so
// they come back even if the shell ends). The screen says how long is left; both Control keys held three seconds end it.
Scope {
    id: root
    readonly property int seconds: 120
    property bool on: false
    property int left: 0
    property int hold: 0
    property real endsAt: 0
    IpcHandler {
        target: "clean"
        function start(): void { if (!holder.running) holder.running = true }
        function stop(): void { holder.running = false }
    }
    Process {
        id: holder
        command: [Quickshell.shellDir + "/bin/sd-clean", String(root.seconds)]
        stdout: SplitParser { onRead: line => {
            const [what, n] = String(line).trim().split(" ")
            if (what === "hold") { root.hold = Number(n); return }
            if (what !== "on") return
            root.endsAt = Date.now() + root.seconds * 1000
            root.left = root.seconds
            root.on = true
        } }
        stderr: StdioCollector { id: complaint }
        onExited: code => {
            if (code !== 0 && !root.on) Quickshell.execDetached(["notify-send", "-a", "Cleaning Mode", "-i", "dialog-warning", "Cleaning mode did not start", complaint.text.trim()])
            root.on = false; root.hold = 0
        }
    }
    Timer { interval: 250; repeat: true; running: root.on; onTriggered: root.left = Math.max(0, Math.ceil((root.endsAt - Date.now()) / 1000)) }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property ShellScreen modelData
            screen: modelData
            visible: root.on
            color: "#e6000000"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sd-shell:cleaning"
            anchors { top: true; bottom: true; left: true; right: true }
            Column {
                anchors.centerIn: parent
                spacing: 12
                Symbol { anchors.horizontalCenter: parent.horizontalCenter; text: "cleaning_services"; size: 64; fill: 1; color: "#ffffff" }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Cleaning Mode"; color: "#ffffff"; font.family: Theme.font; font.pixelSize: 28; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Math.floor(root.left / 60) + ":" + String(root.left % 60).padStart(2, "0")
                    color: "#ffffff"; font.family: Theme.font; font.pixelSize: 56; font.weight: Font.Light; font.features: { "tnum": 1 } }
                Text { anchors.horizontalCenter: parent.horizontalCenter
                    text: root.hold > 0 ? "Keep holding… " + root.hold : "Keyboard, trackpad and screen are off. Hold both Control keys to stop."
                    color: "#b3ffffff"; font.family: Theme.font; font.pixelSize: 14 }
            }
        }
    }
}
