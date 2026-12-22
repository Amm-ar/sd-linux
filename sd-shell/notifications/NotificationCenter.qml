import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// Notification Center, opened by the clock as on a Mac: a column at the right with today's date and the notifications,
// newest first. A click outside closes it.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.notificationCenterOpen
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
        contentHeight: column.height
        clip: true
        MouseArea { width: parent.width; height: column.height }
        Column {
            id: column
            width: parent.width
            spacing: 8
            // Today, as the Calendar widget shows it
            Rectangle {
                width: parent.width; height: 74; radius: 14
                color: Theme.grouped; border.width: 1; border.color: Theme.hairline
                Column {
                    anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    Text { text: Qt.formatDate(clock.date, "dddd").toUpperCase(); color: Theme.red; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Bold }
                    Text { text: Qt.formatDate(clock.date, "d MMMM"); color: Theme.text; font.family: Theme.font; font.pixelSize: 24; font.weight: Font.DemiBold }
                }
                Text {
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    text: root.items.length === 0 ? "No Notifications" : root.items.length + (root.items.length === 1 ? " notification" : " notifications")
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11
                }
            }
            Item {
                width: parent.width; height: 22
                visible: root.items.length > 0
                Text { anchors.verticalCenter: parent.verticalCenter; x: 4; text: "Notifications"; color: "#ffffff"; style: Text.Raised; styleColor: "#66000000"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold }
                MouseArea {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: clear.implicitWidth + 16; height: 22
                    onClicked: root.items.forEach(n => n.dismiss())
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
                        const action = card.modelData.actions.find(a => a.identifier === "default") ?? card.modelData.actions[0]
                        action?.invoke()
                        card.modelData.dismiss()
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
                            Text { width: parent.width; elide: Text.ElideRight; text: card.modelData.summary || card.modelData.appName; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { width: parent.width; text: card.modelData.body; visible: text.length > 0; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
                        }
                        MouseArea {
                            visible: card.containsMouse
                            x: -6; y: -6; width: 20; height: 20
                            onClicked: card.modelData.dismiss()
                            Rectangle { anchors.fill: parent; radius: 10; color: Theme.popover; border.width: 1; border.color: Theme.hairline }
                            Symbol { anchors.centerIn: parent; text: "close"; size: 12 }
                        }
                    }
                }
            }
        }
    }
}
