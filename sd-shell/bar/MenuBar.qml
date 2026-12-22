import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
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
            open: systemMenu.visible
            onClicked: systemMenu.visible = !systemMenu.visible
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
        BarButton {
            id: battery
            visible: UPower.displayDevice?.isLaptopBattery ?? false
            readonly property real level: UPower.displayDevice?.percentage ?? 0
            readonly property bool charging: UPower.displayDevice?.state === UPowerDeviceState.Charging
            Text {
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
            id: wifi
            property int signal: -1
            Symbol { anchors.verticalCenter: parent.verticalCenter; size: 17; fill: 1
                text: wifi.signal < 0 ? "wifi_off" : wifi.signal > 66 ? "wifi" : wifi.signal > 33 ? "wifi_2_bar" : "wifi_1_bar" }
            Process {
                id: nm
                command: ["nmcli", "-t", "-f", "ACTIVE,SIGNAL", "dev", "wifi"]
                stdout: StdioCollector { onStreamFinished: {
                    const line = text.split("\n").find(l => l.startsWith("yes:"))
                    wifi.signal = line ? Number(line.split(":")[1]) : -1
                } }
            }
            Timer { interval: 15000; running: true; repeat: true; triggeredOnStart: true; onTriggered: nm.running = true }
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
