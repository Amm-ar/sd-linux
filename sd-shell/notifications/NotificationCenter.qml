import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core

// Notification Center, opened by the clock as on a Mac: a column at the right with today's date and the notifications,
// newest first. A click outside closes it.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.notificationCenterOpen && screen === Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:notification-center"
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: Theme.menuBarHeight

    readonly property var items: Array.from(Notifications.list ?? []).slice().reverse()
    SystemClock { id: clock; precision: SystemClock.Minutes }

    MouseArea { anchors.fill: parent; onClicked: Shell.notificationCenterOpen = false }

    Flickable {
        anchors { top: parent.top; topMargin: 6; right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 8 }
        width: 340
        // In from the screen's right edge, as the Mac's.
        opacity: root.visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        transform: Translate { x: root.visible ? 0 : 60; Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
        contentHeight: column.height
        clip: true
        MouseArea { width: parent.width; height: column.height }
        Column {
            id: column
            width: parent.width
            spacing: 8
            // The month, as the Calendar widget shows it: today in a red circle; the arrows turn the month.
            Rectangle {
                id: month
                property int shift: 0
                readonly property date first: new Date(clock.date.getFullYear(), clock.date.getMonth() + month.shift, 1)
                readonly property int lead: (month.first.getDay() + 6) % 7 // weeks start on Monday
                readonly property int days: new Date(month.first.getFullYear(), month.first.getMonth() + 1, 0).getDate()
                width: parent.width; height: 214; radius: 14
                color: Theme.grouped; border.width: 1; border.color: Theme.hairline
                Connections { target: Shell; function onNotificationCenterOpenChanged(): void { month.shift = 0 } }
                Text {
                    x: 14; y: 12
                    text: Qt.formatDate(month.first, "MMMM yyyy").toUpperCase()
                    color: Theme.red; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Bold
                }
                Row {
                    anchors { right: parent.right; rightMargin: 8; top: parent.top; topMargin: 6 }
                    MouseArea { width: 22; height: 22; onClicked: month.shift--
                        Symbol { anchors.centerIn: parent; text: "chevron_left"; size: 16; color: Theme.textSecondary } }
                    MouseArea { width: 22; height: 22; onClicked: month.shift++
                        Symbol { anchors.centerIn: parent; text: "chevron_right"; size: 16; color: Theme.textSecondary } }
                }
                Grid {
                    x: 14; y: 34
                    columns: 7
                    readonly property real cell: (month.width - 28) / 7
                    Repeater {
                        model: ["M", "T", "W", "T", "F", "S", "S"]
                        delegate: Text {
                            required property string modelData
                            width: parent.cell; height: 20
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold
                        }
                    }
                    Repeater {
                        model: 42
                        delegate: Item {
                            id: day
                            required property int index
                            readonly property int n: day.index - month.lead + 1
                            readonly property bool inMonth: day.n >= 1 && day.n <= month.days
                            readonly property bool today: day.inMonth && month.shift === 0 && day.n === clock.date.getDate()
                            width: parent.cell; height: 26
                            Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: Theme.red; visible: day.today }
                            Text {
                                anchors.centerIn: parent
                                text: day.inMonth ? day.n : ""
                                color: day.today ? "#ffffff" : (day.index % 7 >= 5 ? Theme.textSecondary : Theme.text)
                                font.family: Theme.font; font.pixelSize: 11; font.weight: day.today ? Font.Bold : Font.Normal
                            }
                        }
                    }
                }
            }
            Item {
                width: parent.width; height: 22
                visible: root.items.length > 0
                Text { anchors.verticalCenter: parent.verticalCenter; x: 4; text: "Notifications"; color: "#ffffff"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold
                    layer.enabled: true; layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#99000000"; shadowBlur: 0.3; shadowVerticalOffset: 1; shadowHorizontalOffset: 0 } }
                MouseArea {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: clear.implicitWidth + 16; height: 22
                    onClicked: root.items.forEach(n => Notifications.dismiss(n))
                    Rectangle { anchors.fill: parent; radius: 11; color: Theme.popover; border.width: 1; border.color: Theme.hairline }
                    Text { id: clear; anchors.centerIn: parent; text: "Clear All"; color: Theme.text; font.family: Theme.font; font.pixelSize: 11 }
                }
            }
            Repeater {
                model: root.items
                delegate: MouseArea {
                    id: card
                    required property var modelData
                    width: column.width
                    height: body.height
                    hoverEnabled: true
                    onClicked: {
                        const action = card.modelData.actions.find(a => a.identifier === "default")
                        action?.invoke()
                        Notifications.dismiss(card.modelData)
                    }
                    Rectangle {
                        id: body
                        width: parent.width
                        height: Math.max(60, words.implicitHeight + 20)
                        radius: 14
                        color: Theme.popover; border.width: 1; border.color: Theme.hairline
                        Image {
                            id: icon
                            x: 10; y: 10; width: 32; height: 32
                            source: card.modelData.image || Quickshell.iconPath(card.modelData.appIcon || Apps.entryFor(card.modelData.desktopEntry)?.icon || Apps.entryFor(card.modelData.appName)?.icon || "", "dialog-information")
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                        }
                        Column {
                            id: words
                            anchors { left: icon.right; leftMargin: 10; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 10 }
                            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: card.modelData.summary || card.modelData.appName; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { width: parent.width; textFormat: Text.PlainText; text: card.modelData.body; visible: text.length > 0; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
                        }
                        MouseArea {
                            visible: card.containsMouse
                            x: -6; y: -6; width: 20; height: 20
                            onClicked: Notifications.dismiss(card.modelData)
                            Rectangle { anchors.fill: parent; radius: 10; color: Theme.popover; border.width: 1; border.color: Theme.hairline }
                            Symbol { anchors.centerIn: parent; text: "close"; size: 12 }
                        }
                    }
                }
            }
        }
    }
}
