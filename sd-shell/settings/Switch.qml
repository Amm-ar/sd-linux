import QtQuick
import qs.core
// The Mac's switch: the accent when on, a white knob that slides.
MouseArea {
    id: root
    property bool on: false
    signal toggled(bool on)
    width: 38; height: 22
    onClicked: root.toggled(!root.on)
    Rectangle {
        anchors.fill: parent; radius: 11
        color: root.on ? Theme.accent : (Theme.dark ? "#48484a" : "#d1d1d6")
        Behavior on color { ColorAnimation { duration: 140 } }
        Rectangle {
            x: root.on ? parent.width - width - 2 : 2; y: 2; width: 18; height: 18; radius: 9; color: "#ffffff"
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }
}
