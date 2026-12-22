import QtQuick
import qs.core
// A menu bar item: a rounded highlight under the pointer or while its menu is open.
MouseArea {
    id: root
    property bool open: false
    default property alias content: row.data
    implicitWidth: row.implicitWidth + 16
    implicitHeight: Theme.menuBarHeight
    hoverEnabled: true
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: 2
        radius: 5
        color: root.open ? Theme.hover : root.containsMouse ? Theme.hover : "transparent"
    }
    Row { id: row; anchors.centerIn: parent; spacing: 5 }
}
