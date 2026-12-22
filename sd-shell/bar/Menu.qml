import QtQuick
import Quickshell
import qs.core
// A Mac menu under a menu bar item: rows of text, separators, a blue row under the pointer. rows: [{ text, action } | { separator: true }]
PopupWindow {
    id: root
    property Item opener
    property var rows: []
    // Under its opener, or at a point of it (a right-click): at.x, at.y >= 0.
    property point at: Qt.point(-1, -1)
    anchor.item: opener
    anchor.rect.x: at.x >= 0 ? at.x : 0
    anchor.rect.y: at.y >= 0 ? at.y : (opener ? opener.height + 2 : 0)
    grabFocus: true
    color: "transparent"
    implicitWidth: 240
    implicitHeight: column.implicitHeight + 10
    Rectangle {
        anchors.fill: parent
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
                    height: modelData.separator ? 11 : 22
                    Rectangle {
                        visible: !!parent.modelData.separator
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Theme.hairline
                    }
                    MouseArea {
                        id: hit
                        visible: !parent.modelData.separator
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: { root.visible = false; parent.modelData.action?.() }
                        Rectangle { anchors.fill: parent; radius: 4; color: hit.containsMouse ? Theme.accent : "transparent" }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 10
                            text: parent.parent.modelData.text ?? ""
                            color: hit.containsMouse ? "#ffffff" : Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.textSize
                        }
                    }
                }
            }
        }
    }
}
