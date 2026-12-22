import QtQuick
import Quickshell
import qs.core
// A Mac menu: rows of text, separators, a blue row under the pointer.
// rows: [{ text, action, checked, disabled } | { separator: true } | { header: "Title" }]
PopupWindow {
    id: root
    property Item opener
    property var rows: []
    // Under its opener, or at a point of it (a right-click): at.x, at.y >= 0.
    property point at: Qt.point(-1, -1)
    // Above its opener, centred on it (the Dock's menus).
    property bool above: false
    signal chosen()
    // Shown while Shell.menu is its key (and it is ready: a menu waiting for its rows); no pointer grab, so a click on
    // another menu bar item reaches it at once (bar/MenuCatcher.qml closes it on a click elsewhere).
    property string key: ""
    property bool ready: true
    visible: root.key.length > 0 && Shell.menu === root.key && root.ready
    anchor.item: opener
    anchor.rect.x: above ? (opener?.width ?? 0) / 2 : at.x >= 0 ? at.x : 0
    anchor.rect.y: above ? -8 : at.y >= 0 ? at.y : (opener ? opener.height + 2 : 0)
    anchor.gravity: above ? Edges.Top : (Edges.Bottom | Edges.Right)
    color: "transparent"
    implicitWidth: 240
    implicitHeight: column.implicitHeight + 10
    Rectangle {
        anchors.fill: parent
        // A quick fade in, as a Mac's menus open.
        opacity: root.visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 90 } }
        radius: 8
        color: Theme.popover
        border.width: 1
        border.color: Theme.hairline
        Column {
            id: column
            anchors.fill: parent
            anchors.margins: 5
            Repeater {
                model: root.rows
                delegate: Item {
                    required property var modelData
                    width: column.width
                    height: modelData.separator ? 11 : modelData.header ? 20 : 22
                    Rectangle {
                        visible: !!parent.modelData.separator
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Theme.hairline
                    }
                    Text {
                        visible: !!parent.modelData.header
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        text: parent.modelData.header ?? ""
                        color: Theme.textSecondary
                        font.family: Theme.font; font.pixelSize: Theme.smallSize; font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: hit
                        visible: !parent.modelData.separator && !parent.modelData.header
                        enabled: !parent.modelData.disabled
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { Shell.menu = ""; root.chosen(); parent.modelData.action?.() }
                        Rectangle { anchors.fill: parent; radius: 4; color: hit.containsMouse && hit.enabled ? Theme.accent : "transparent" }
                        Text {
                            visible: !!parent.parent.modelData.checked
                            anchors.verticalCenter: parent.verticalCenter
                            x: 6
                            text: "✓"
                            color: hit.containsMouse ? "#ffffff" : Theme.text
                            font.family: Theme.font; font.pixelSize: Theme.textSize
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 22
                            width: parent.width - 30
                            elide: Text.ElideRight
                            text: parent.parent.modelData.text ?? ""
                            color: !hit.enabled ? Theme.textTertiary : hit.containsMouse ? "#ffffff" : Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.textSize
                        }
                    }
                }
            }
        }
    }
}
