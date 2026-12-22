import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import qs.core

// Volume and brightness as a Mac shows them since Sonoma: a small panel under the menu bar's right end, a glyph and a
// bar, gone after a moment. Shown by the keys (sd-shell-ipc osd volumeUp, …) or any change of the default output.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: card.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:osd"
    anchors { top: true; right: true }
    margins { top: Theme.menuBarHeight + 6; right: 8 }
    implicitWidth: 240
    implicitHeight: 52
    mask: Region {}

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source] }
    property real brightness: 0
    Process {
        id: readBrightness
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { onStreamFinished: root.brightness = Number((text.split(",")[3] ?? "0").replace("%", "")) / 100 }
    }
    readonly property bool shown: Shell.osd.length > 0
    readonly property real level: Shell.osd === "brightness" ? root.brightness
        : Shell.osd === "mic" ? (root.source?.audio?.muted ? 0 : 1)
        : root.sink?.audio?.muted ? 0 : (root.sink?.audio?.volume ?? 0)
    readonly property string glyph: Shell.osd === "brightness" ? "brightness_6"
        : Shell.osd === "mic" ? (root.source?.audio?.muted ? "mic_off" : "mic")
        : root.sink?.audio?.muted || root.level === 0 ? "volume_off" : root.level < 0.5 ? "volume_down" : "volume_up"

    Connections {
        target: Shell
        function onOsdPingChanged(): void {
            if (Shell.osd === "brightness") delayRead.restart()
            hide.restart()
        }
    }
    Timer { id: delayRead; interval: 60; onTriggered: readBrightness.running = true }
    Timer { id: hide; interval: 1600; onTriggered: Shell.osd = "" }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: 12
        color: Theme.popover
        border.width: 1
        border.color: Theme.hairline
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Row {
            anchors.centerIn: parent
            spacing: 10
            Symbol { anchors.verticalCenter: parent.verticalCenter; text: root.glyph; size: 20; fill: 1 }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 170; height: 6; radius: 3
                color: Theme.hairline
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, root.level)); height: parent.height; radius: 3
                    color: Theme.text
                    Behavior on width { NumberAnimation { duration: 120 } }
                }
            }
        }
    }
}
