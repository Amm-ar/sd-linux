import QtQuick
import qs.core
// A Mac push button: rounded, white (or the accent when it is the default one).
MouseArea {
    id: root
    property string text
    property bool primary: false
    width: Math.max(80, label.implicitWidth + 24); height: 24
    Rectangle { anchors.fill: parent; radius: 6; color: root.primary ? Theme.accent : (Theme.dark ? "#48484a" : "#ffffff")
        border.width: root.primary ? 0 : 1; border.color: Theme.hairline; opacity: root.pressed ? 0.8 : 1 }
    Text { id: label; anchors.centerIn: parent; text: root.text; color: root.primary ? "#ffffff" : Theme.text; font.family: Theme.font; font.pixelSize: 13 }
}
