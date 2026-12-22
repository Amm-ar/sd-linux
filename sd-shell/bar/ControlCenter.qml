import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.core
import qs.notifications

// Control Center as macOS Sonoma has it, under the menu bar's right end: Wi-Fi and Bluetooth, Do Not Disturb and Dark
// Mode, then Display and Sound, then what is playing. A click outside closes it.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: (Shell.controlCenterOpen) && screen === Quickshell.screens[0] // one screen only: two would fight over the keyboard
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:control-center"
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: Theme.menuBarHeight

    readonly property PwNode sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [root.sink] }
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    property string wifiName: ""
    property bool wifiOn: true
    property real brightness: 0.5

    Process {
        id: readWifi
        command: ["sh", "-c", "nmcli radio wifi; nmcli -t -f ACTIVE,SSID dev wifi | grep '^yes:' | cut -d: -f2-"]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); root.wifiOn = l[0] === "enabled"; root.wifiName = l[1] ?? "" } }
    }
    Process {
        id: readBrightness
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { onStreamFinished: root.brightness = Number((text.split(",")[3] ?? "50").replace("%", "")) / 100 }
    }
    onVisibleChanged: if (visible) { readWifi.running = true; readBrightness.running = true }

    MouseArea { anchors.fill: parent; onClicked: Shell.controlCenterOpen = false }

    // A rounded block, as the Control Center groups its controls.
    component Block: Rectangle {
        radius: 12
        color: Theme.grouped
        border.width: 1
        border.color: Theme.hairline
    }
    // A round glyph, blue when on, and its name and state beside it.
    component Toggle: MouseArea {
        id: t
        property string glyph
        property string name
        property string state
        property bool on
        height: 40
        Rectangle {
            id: disc
            width: 28; height: 28; radius: 14
            anchors.verticalCenter: parent.verticalCenter
            color: t.on ? Theme.accent : Theme.hover
            Symbol { anchors.centerIn: parent; text: t.glyph; size: 16; fill: 1; color: t.on ? "#ffffff" : Theme.text }
        }
        Column {
            anchors { left: disc.right; leftMargin: 8; right: parent.right; verticalCenter: parent.verticalCenter }
            Text { width: parent.width; elide: Text.ElideRight; text: t.name; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
            Text { width: parent.width; elide: Text.ElideRight; text: t.state; visible: text.length > 0; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
        }
    }
    component Slider: Item {
        id: s
        property string title
        property string glyph
        property real value
        signal moved(real value)
        height: 54
        Text { x: 12; y: 8; text: s.title; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
        Rectangle {
            id: track
            x: 12; y: 28; width: s.width - 24; height: 18; radius: 9
            color: Theme.dark ? "#3a3a3c" : "#d1d1d6"
            Rectangle { width: Math.max(18, track.width * s.value); height: parent.height; radius: 9; color: "#ffffff"; border.width: 1; border.color: Theme.dark ? "#48484a" : "#c7c7cc" }
            Symbol { x: 4; anchors.verticalCenter: parent.verticalCenter; text: s.glyph; size: 12; fill: 1; color: Theme.textSecondary }
            MouseArea {
                anchors.fill: parent
                onPressed: mouse => s.moved(Math.max(0, Math.min(1, mouse.x / track.width)))
                onPositionChanged: mouse => { if (pressed) s.moved(Math.max(0, Math.min(1, mouse.x / track.width))) }
            }
        }
    }

    Column {
        anchors { top: parent.top; topMargin: 6; right: parent.right; rightMargin: 8 }
        width: 320
        // In from the menu bar: a fade and a short drop.
        opacity: root.visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
        transform: Translate { y: root.visible ? 0 : -8; Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
        spacing: 8
        MouseArea { width: parent.width; height: col.height
            Column {
                id: col
                width: parent.width
                spacing: 8
                Row {
                    spacing: 8
                    Block {
                        width: 156; height: 100
                        Column {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 8; topMargin: 8 }
                            Toggle {
                                width: parent.width; glyph: "wifi"; name: "Wi-Fi"; on: root.wifiOn
                                state: !root.wifiOn ? "Off" : root.wifiName || "Not Connected"
                                onClicked: { Quickshell.execDetached(["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"]); root.wifiOn = !root.wifiOn }
                            }
                            Toggle {
                                width: parent.width; glyph: "bluetooth"; name: "Bluetooth"
                                on: Bluetooth.defaultAdapter?.enabled ?? false
                                state: on ? "On" : "Off"
                                onClicked: if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled
                            }
                        }
                    }
                    Column {
                        spacing: 8
                        Block {
                            width: 156; height: 46
                            Toggle {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                                glyph: "do_not_disturb_on"; name: "Do Not Disturb"; on: Notifications.doNotDisturb; state: on ? "On" : ""
                                onClicked: Notifications.doNotDisturb = !Notifications.doNotDisturb
                            }
                        }
                        Block {
                            width: 156; height: 46
                            Toggle {
                                anchors { fill: parent; leftMargin: 10; rightMargin: 8 }
                                glyph: "dark_mode"; name: "Dark Mode"; on: Theme.dark; state: ""
                                onClicked: Settings.data.scheme = Theme.dark ? "light" : "dark"
                            }
                        }
                    }
                }
                Block {
                    width: parent.width; height: 54
                    Slider {
                        width: parent.width; title: "Display"; glyph: "brightness_6"; value: root.brightness
                        onMoved: v => { root.brightness = v; Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(v * 100)) + "%"]) }
                    }
                }
                Block {
                    width: parent.width; height: 54
                    Slider {
                        width: parent.width; title: "Sound"; glyph: "volume_up"; value: root.sink?.audio?.volume ?? 0
                        onMoved: v => { if (root.sink?.audio) { root.sink.audio.muted = false; root.sink.audio.volume = v } }
                    }
                }
                Block {
                    width: parent.width; height: 64
                    visible: root.player !== null
                    Image {
                        id: art
                        x: 10; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44
                        source: root.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        Rectangle { anchors.fill: parent; radius: 6; color: "transparent"; border.width: 1; border.color: Theme.hairline }
                    }
                    Column {
                        anchors { left: art.right; leftMargin: 10; right: keys.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        Text { width: parent.width; elide: Text.ElideRight; text: root.player?.trackTitle || "Not Playing"; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; text: root.player?.trackArtist ?? ""; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
                    }
                    Row {
                        id: keys
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 6
                        MouseArea { width: 24; height: 24; onClicked: root.player?.previous()
                            Symbol { anchors.centerIn: parent; text: "skip_previous"; size: 20; fill: 1 } }
                        MouseArea { width: 24; height: 24; onClicked: root.player?.togglePlaying()
                            Symbol { anchors.centerIn: parent; text: root.player?.isPlaying ? "pause" : "play_arrow"; size: 22; fill: 1 } }
                        MouseArea { width: 24; height: 24; onClicked: root.player?.next()
                            Symbol { anchors.centerIn: parent; text: "skip_next"; size: 20; fill: 1 } }
                    }
                }
            }
        }
    }
}
