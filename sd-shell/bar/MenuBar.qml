import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import qs.core

// The menu bar: the system menu and the app in front on the left; battery, Wi-Fi and the clock on the right.
PanelWindow {
    id: bar
    required property ShellScreen modelData
    screen: modelData
    WlrLayershell.namespace: "sd-shell:menubar"
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.menuBarHeight
    exclusiveZone: Theme.menuBarHeight
    color: Theme.menuBar

    function run(command: var): void { Quickshell.execDetached(command) }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 8
        height: parent.height
        BarButton {
            id: systemButton
            open: Shell.menu === "system"
            onClicked: Shell.toggleMenu("system")
            Item {
                width: 15; height: 15
                anchors.verticalCenter: parent.verticalCenter
                Image { id: swirl; anchors.fill: parent; source: "file:///usr/share/desktop-base/debian-logos/logo.svg"; sourceSize: Qt.size(30, 30); visible: false; layer.enabled: true }
                Rectangle {
                    anchors.fill: parent; color: Theme.text; layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: swirl; maskThresholdMin: 0.3; maskSpreadAtMin: 0.4 }
                }
            }
        }
        BarButton {
            Text {
                text: Apps.active ? Apps.nameOf(Apps.active.appId) : "Finder"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.textSize
                font.weight: Font.Bold
            }
        }
    }

    Menu {
        id: systemMenu
        key: "system"
        opener: systemButton
        rows: [
            { text: "About This Computer", action: () => bar.run([Quickshell.shellDir + "/bin/sd-shell-ipc", "settings", "about"]) },
            { separator: true },
            { text: "System Settings…", action: () => bar.run([Quickshell.shellDir + "/bin/sd-shell-ipc", "settings", "open"]) },
            { separator: true },
            { text: "Sleep", action: () => bar.run(["systemctl", "suspend"]) },
            { text: "Restart…", action: () => bar.run(["systemctl", "reboot"]) },
            { text: "Shut Down…", action: () => bar.run(["systemctl", "poweroff"]) },
            { separator: true },
            { text: "Lock Screen", action: () => bar.run([Quickshell.shellDir + "/bin/sd-shell-ipc", "lock", "now"]) },
            { text: "Log Out…", action: () => bar.run(["labwc", "--exit"]) }
        ]
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 8
        height: parent.height
        // Menu extras: the apps' tray icons, as the Mac's menu bar keeps them. A click activates, right-click their menu.
        Repeater {
            model: SystemTray.items
            delegate: BarButton {
                id: extra
                required property var modelData
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton || extra.modelData.onlyMenu) {
                        const at = extra.mapToItem(bar.contentItem, 0, extra.height)
                        extra.modelData.display(bar, at.x, at.y)
                    } else extra.modelData.activate()
                }
                Image { anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; sourceSize: Qt.size(32, 32)
                    source: extra.modelData.icon }
            }
        }
        BarButton {
            id: battery
            visible: UPower.displayDevice?.isLaptopBattery ?? false
            open: Shell.menu === "battery"
            onClicked: Shell.toggleMenu("battery")
            BatteryMenu { id: batteryMenu; opener: battery }
            readonly property real level: UPower.displayDevice?.percentage ?? 0
            readonly property bool charging: UPower.displayDevice?.state === UPowerDeviceState.Charging
            Text {
                visible: Settings.data.batteryPercent
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(battery.level * 100) + "%"
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize
            }
            Item {
                width: 25; height: 12
                anchors.verticalCenter: parent.verticalCenter
                Rectangle { width: 22; height: 12; radius: 3.5; color: "transparent"; border.width: 1; border.color: Theme.textSecondary
                    Rectangle { x: 2; y: 2; height: 8; radius: 1.5; width: Math.max(1, 18 * battery.level)
                        color: battery.charging ? Theme.green : battery.level < 0.2 ? Theme.red : Theme.text } }
                Rectangle { x: 23; y: 4; width: 2; height: 4; radius: 1; color: Theme.textSecondary }
            }
        }
        BarButton {
            id: net
            open: Shell.menu === "network"
            onClicked: Shell.toggleMenu("network")
            NetworkMenu { id: netMenu; opener: net }
            // What the Mac shows: the hotspot being shared, Wi-Fi, mobile data, or Wi-Fi off.
            property string glyph: "wifi_off"
            Symbol { anchors.verticalCenter: parent.verticalCenter; size: 17; fill: 1; text: net.glyph }
            Process {
                id: nm
                command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "dev"]
                stdout: StdioCollector { onStreamFinished: {
                    const rows = text.trim().split("\n").map(l => l.split(":"))
                    const wifi = rows.find(r => r[0] === "wifi" && r[1] === "connected")
                    const cell = rows.find(r => r[0] === "gsm" && r[1] === "connected")
                    net.glyph = wifi && wifi[2] === "Hotspot" ? "wifi_tethering" : wifi ? "wifi" : cell ? "signal_cellular_alt" : "wifi_off"
                } }
            }
            Timer { interval: 10000; running: true; repeat: true; triggeredOnStart: true; onTriggered: nm.running = true }
        }
        BarButton {
            open: Shell.controlCenterOpen
            onClicked: Shell.openOnly("control")
            Symbol { anchors.verticalCenter: parent.verticalCenter; text: "toggle_on"; size: 18; fill: 1 }
        }
        BarButton {
            open: Shell.notificationCenterOpen
            onClicked: Shell.openOnly("notifications")
            Text {
                SystemClock { id: clock; precision: SystemClock.Minutes }
                text: Qt.formatDateTime(clock.date, Settings.data.clock24 ? "ddd d MMM  HH:mm" : "ddd d MMM  h:mm AP")
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize
            }
        }
    }
}
