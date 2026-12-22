import QtQuick
import qs.core
// A segmented control: the choices side by side, the chosen one raised. choices: [{ label, value }]
Rectangle {
    id: root
    property var choices: []
    property var value
    signal chosen(var value)
    width: row.width + 4; height: 24; radius: 7
    color: Theme.dark ? "#3a3a3c" : "#e3e3e8"
    Row {
        id: row
        x: 2; y: 2
        Repeater {
            model: root.choices
            delegate: MouseArea {
                required property var modelData
                width: Math.max(54, label.implicitWidth + 20); height: 20
                onClicked: root.chosen(modelData.value)
                Rectangle { anchors.fill: parent; radius: 5; visible: root.value === parent.modelData.value
                    color: Theme.dark ? "#636366" : "#ffffff"; border.width: 1; border.color: Theme.hairline }
                Text { id: label; anchors.centerIn: parent; text: parent.modelData.label; color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
            }
        }
    }
}
