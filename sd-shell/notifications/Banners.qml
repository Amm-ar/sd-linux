import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.core

// New notifications as a Mac shows them: banners at the top right, under the menu bar, gone after a few seconds.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: Notifications.banners.length > 0 && screen === Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:banners"
    anchors { top: true; right: true }
    margins { top: Theme.menuBarHeight + 6; right: 8 }
    implicitWidth: 360
    implicitHeight: column.implicitHeight
    mask: Region { item: column }

    Column {
        id: column
        width: parent.width
        spacing: 8
        Repeater {
            model: Notifications.banners
            delegate: MouseArea {
                id: banner
                required property var modelData
                width: column.width
                height: card.height
                hoverEnabled: true
                // Each new banner slides in from the right.
                transform: Translate { id: slide; x: 380 }
                Component.onCompleted: slideIn.start()
                NumberAnimation { id: slideIn; target: slide; property: "x"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                onClicked: {
                    const action = banner.modelData.actions.find(a => a.identifier === "default") // only the default: never "Delete" by a click
                    action?.invoke()
                    Notifications.dismiss(banner.modelData)
                }
                Timer {
                    interval: banner.modelData.urgency === NotificationUrgency.Critical ? 15000 : 5000
                    running: !banner.containsMouse
                    onTriggered: Notifications.hideBanner(banner.modelData)
                }
                Rectangle {
                    id: card
                    width: parent.width
                    height: Math.max(64, content.implicitHeight + 22)
                    radius: 14
                    color: Theme.popover
                    border.width: 1
                    border.color: Theme.hairline
                    Image {
                        id: appIcon
                        x: 12; y: 12; width: 36; height: 36
                        source: banner.modelData.image || Quickshell.iconPath(banner.modelData.appIcon || Apps.entryFor(banner.modelData.desktopEntry)?.icon || Apps.entryFor(banner.modelData.appName)?.icon || "", "dialog-information")
                        sourceSize: Qt.size(72, 72)
                        fillMode: Image.PreserveAspectFit
                    }
                    Column {
                        id: content
                        anchors { left: appIcon.right; leftMargin: 10; right: parent.right; rightMargin: 12; top: parent.top; topMargin: 11 }
                        spacing: 1
                        Item {
                            width: parent.width; height: title.implicitHeight
                            Text {
                                id: title
                                width: parent.width - when.width - 8
                                textFormat: Text.PlainText
                                text: banner.modelData.summary || banner.modelData.appName
                                elide: Text.ElideRight
                                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize; font.weight: Font.DemiBold
                            }
                            Text { id: when; anchors.right: parent.right; text: "now"; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.smallSize }
                        }
                        Text {
                            width: parent.width
                            text: banner.modelData.body
                            textFormat: Text.PlainText
                            visible: text.length > 0
                            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                            color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize - 1
                        }
                    }
                    // Close, on hover, at the top left corner, as on a Mac
                    MouseArea {
                        visible: banner.containsMouse
                        x: -6; y: -6; width: 20; height: 20
                        onClicked: Notifications.dismiss(banner.modelData)
                        Rectangle { anchors.fill: parent; radius: 10; color: Theme.popover; border.width: 1; border.color: Theme.hairline }
                        Symbol { anchors.centerIn: parent; text: "close"; size: 12 }
                    }
                }
            }
        }
    }
}
