pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.iris.style

// Two values on one track, a low and a high one, with marks where a value is suggested. It writes when let go.
Item {
    id: root

    property real from: 0
    property real to: 100
    property int step: 5
    property int gap: 5 // the least between the two
    property int low: 0
    property int high: 100
    property bool single: false // only the high one
    property var marks: []
    property string accessibleName: ""
    readonly property int shownLow: root.held ? root._low : root.low
    readonly property int shownHigh: root.held ? root._high : root.high
    readonly property bool held: area.pressed || settle.running
    signal picked(int low, int high)

    property int _low: 0
    property int _high: 0
    readonly property real d: IrisStyle.density
    readonly property real knob: Math.round(18 * root.d)
    implicitHeight: Math.round(30 * root.d)
    function at(value: real): real { return root.knob / 2 + (value - root.from) / (root.to - root.from) * (root.width - root.knob) }
    function valueAt(x: real): int {
        const raw = root.from + (x - root.knob / 2) / (root.width - root.knob) * (root.to - root.from)
        return Math.round(Math.max(root.from, Math.min(root.to, raw)) / root.step) * root.step
    }
    function move(high: bool, value: int): void {
        if (high) root._high = Math.max(root.from + root.gap, Math.min(root.to, value))
        else root._low = Math.max(root.from, Math.min(root.to - root.gap, value))
        // One pushes the other along.
        if (high) root._low = Math.min(root._low, root._high - root.gap)
        else root._high = Math.max(root._high, root._low + root.gap)
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: Math.round(6 * root.d)
        radius: height / 2
        color: IrisStyle.fillActive
        Rectangle {
            x: root.single ? 0 : root.at(root.shownLow)
            width: root.at(root.shownHigh) - x
            height: parent.height
            radius: parent.radius
            color: IrisStyle.accent
        }
    }
    Repeater {
        model: root.marks
        Rectangle {
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            x: root.at(modelData) - width / 2
            width: Math.max(2, Math.round(2 * root.d))
            height: Math.round(12 * root.d)
            radius: width / 2
            color: IrisStyle.textTertiary
        }
    }
    component Knob: Rectangle {
        property int value
        anchors.verticalCenter: parent.verticalCenter
        x: root.at(value) - width / 2
        width: root.knob
        height: root.knob
        radius: width / 2
        color: IrisStyle.text
        border.width: Math.max(2, Math.round(3 * root.d))
        border.color: IrisStyle.accent
        Behavior on x { enabled: !area.pressed; NumberAnimation { duration: IrisStyle.duration(160); easing.type: IrisStyle.feedbackEasing } }
    }
    Knob { visible: !root.single; value: root.shownLow }
    Knob { value: root.shownHigh }

    MouseArea {
        id: area
        property bool high: true
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        onPressed: event => {
            root._low = root.low
            root._high = root.high
            const toLow = Math.abs(event.x - root.at(root.low)), toHigh = Math.abs(event.x - root.at(root.high))
            area.high = root.single || toHigh < toLow || (toHigh === toLow && event.x >= root.at(root.high))
            root.move(area.high, root.valueAt(event.x))
        }
        onPositionChanged: event => root.move(area.high, root.valueAt(event.x))
        onReleased: {
            settle.restart()
            if (root._low !== root.low || root._high !== root.high) root.picked(root._low, root._high)
        }
    }
    // The new values take a moment to come back: the knobs wait where they were let go.
    Timer { id: settle; interval: 1200 }
    activeFocusOnTab: true
    Keys.onPressed: event => {
        const by = event.key === Qt.Key_Right || event.key === Qt.Key_Up ? root.step : event.key === Qt.Key_Left || event.key === Qt.Key_Down ? -root.step : 0
        if (by === 0) return
        event.accepted = true
        if (!settle.running) { root._low = root.low; root._high = root.high }
        const high = root.single || !(event.modifiers & Qt.ShiftModifier)
        root.move(high, (high ? root._high : root._low) + by)
        settle.restart()
        root.picked(root._low, root._high)
    }
    Accessible.role: Accessible.Slider
    Accessible.name: root.accessibleName
}
