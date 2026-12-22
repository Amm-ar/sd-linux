import QtQuick
import qs.core
// A Mac slider: a thin track, the part up to the knob in the accent, a white round knob.
Item {
    id: root
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0
    signal moved(real value)
    width: 220; height: 22
    readonly property real share: (root.value - root.from) / Math.max(0.0001, root.to - root.from)
    function pick(x: real): void {
        let v = root.from + Math.max(0, Math.min(1, x / root.width)) * (root.to - root.from)
        if (root.step > 0) v = Math.round(v / root.step) * root.step
        root.moved(v)
    }
    Rectangle { y: 9; width: parent.width; height: 4; radius: 2; color: Theme.dark ? "#48484a" : "#d1d1d6" }
    Rectangle { y: 9; width: parent.width * root.share; height: 4; radius: 2; color: Theme.accent }
    Rectangle { x: Math.max(0, Math.min(parent.width - width, parent.width * root.share - width / 2)); y: 1; width: 20; height: 20; radius: 10
        color: "#ffffff"; border.width: 1; border.color: Theme.dark ? "#636366" : "#c7c7cc" }
    MouseArea {
        anchors.fill: parent
        onPressed: mouse => root.pick(mouse.x)
        onPositionChanged: mouse => { if (pressed) root.pick(mouse.x) }
    }
}
