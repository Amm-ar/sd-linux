import QtQuick
import qs.modules.common.widgets
import qs.modules.iris.style

Item {
    id: button
    property string glyph: ""
    property string name: ""
    property bool danger: false
    property bool bare: false // only a highlight, over a button the app draws
    signal pressed()
    implicitWidth: Math.round(28 * IrisStyle.density)

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.height - 3, Math.round(20 * IrisStyle.density))
        height: width
        radius: width / 2
        color: button.danger ? IrisStyle.danger : IrisStyle.text
        opacity: area.pressed ? 0.34 : area.containsMouse ? (button.danger ? 0.26 : 0.16) : 0
        Behavior on opacity { NumberAnimation { duration: IrisStyle.duration(120); easing.type: IrisStyle.feedbackEasing } }
    }
    MaterialSymbol {
        anchors.centerIn: parent
        visible: !button.bare
        text: button.glyph
        iconSize: Math.round(14 * IrisStyle.density)
        color: area.containsMouse ? (button.danger ? IrisStyle.danger : IrisStyle.text) : IrisStyle.textSecondary
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.pressed()
    }
    Accessible.role: Accessible.Button
    Accessible.name: button.name
    Accessible.onPressAction: button.pressed()
}
