import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.core

// The battery's menu, as a Mac's: the charge and where power comes from, then Low Power Mode, the charge limit, the
// quiet fan and how warm it runs.
PopupWindow {
    id: root
    property Item opener
    anchor.item: opener
    anchor.rect.y: opener ? opener.height + 2 : 0
    anchor.rect.x: opener ? opener.width - implicitWidth : 0
    visible: Shell.menu === "battery"
    color: "transparent"
    implicitWidth: 310
    implicitHeight: column.implicitHeight + 16
    readonly property var battery: UPower.displayDevice
    readonly property bool charging: root.battery?.state === UPowerDeviceState.Charging
    readonly property bool plugged: !UPower.onBattery
    function hours(seconds: real): string {
        const m = Math.round(seconds / 60)
        return m <= 0 ? "" : Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0")
    }

    component Line: Text { color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize }
    component Rule: Rectangle { width: column.width; height: 1; color: Theme.hairline }
    component Switch: MouseArea {
        id: sw
        property string label
        property bool on
        width: column.width; height: 26
        Line { anchors.verticalCenter: parent.verticalCenter; text: sw.label }
        Rectangle {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 32; height: 18; radius: 9
            color: sw.on ? Theme.accent : Theme.hairline
            Rectangle { x: sw.on ? parent.width - width - 2 : 2; y: 2; width: 14; height: 14; radius: 7; color: "#ffffff"
                Behavior on x { NumberAnimation { duration: 120 } } }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: Theme.popover
        border.width: 1
        border.color: Theme.hairline
        Column {
            id: column
            anchors { fill: parent; margins: 12 }
            spacing: 6
            Item {
                width: column.width; height: 20
                Line { text: "Battery"; font.weight: Font.Bold }
                Line { anchors.right: parent.right; text: Math.round((root.battery?.percentage ?? 0) * 100) + "%"; color: Theme.textSecondary }
            }
            Line {
                color: Theme.textSecondary; font.pixelSize: Theme.smallSize + 1
                text: root.charging ? "Charging" + (root.hours(root.battery?.timeToFull ?? 0) ? " · " + root.hours(root.battery.timeToFull) + " until full" : "")
                    : root.plugged ? "Power Source: Power Adapter"
                    : "Power Source: Battery" + (root.hours(root.battery?.timeToEmpty ?? 0) ? " · " + root.hours(root.battery.timeToEmpty) + " left" : "")
            }
            Rule {}
            Switch { label: "Low Power Mode"; on: Power.lowPower; onClicked: Power.setLowPower(!Power.lowPower) }
            Item {
                width: column.width; height: 28
                Line { anchors.verticalCenter: parent.verticalCenter; text: "Charge Limit" }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    Repeater {
                        model: [80, 85, 90, 95, 100]
                        delegate: MouseArea {
                            required property int modelData
                            width: 40; height: 22
                            onClicked: Power.setChargeLimit(modelData)
                            Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 6
                                color: Power.chargeStop === parent.modelData ? Theme.accent : Theme.hover }
                            Text { anchors.centerIn: parent; text: parent.modelData + "%"; font.family: Theme.font; font.pixelSize: 11
                                color: Power.chargeStop === parent.modelData ? "#ffffff" : Theme.text }
                        }
                    }
                }
            }
            Switch { label: "Quiet Fan"; on: Power.fanQuiet; onClicked: Power.setFanQuiet(!Power.fanQuiet) }
            Rule {}
            Line {
                color: Theme.textSecondary; font.pixelSize: Theme.smallSize + 1
                text: "CPU " + Power.cpuTemp + " °C · Fan " + (Power.fanRpm > 0 ? Power.fanRpm + " rpm" : "off") + (Power.fanHot ? " · cooling" : "")
            }
        }
    }
}
