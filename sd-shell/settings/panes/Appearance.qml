import QtQuick
import qs.core
import qs.settings

// Appearance: Light, Dark or Auto, as small pictures of a window; and the accent colour.
Column {
    spacing: 20
    Group {
        title: "Appearance"
        Item {
            width: parent.width; height: 120
            Row {
                anchors.centerIn: parent
                spacing: 24
                Repeater {
                    model: [{ label: "Auto", value: "auto" }, { label: "Light", value: "light" }, { label: "Dark", value: "dark" }]
                    delegate: MouseArea {
                        id: card
                        required property var modelData
                        width: 86; height: 96
                        onClicked: Settings.data.scheme = modelData.value
                        Rectangle {
                            width: 86; height: 58; radius: 8; clip: true
                            border.width: Settings.data.scheme === card.modelData.value ? 3 : 1
                            border.color: Settings.data.scheme === card.modelData.value ? Theme.accent : Theme.hairline
                            color: card.modelData.value === "dark" ? "#1e1e1e" : "#ececec"
                            Rectangle { visible: card.modelData.value === "auto"; x: parent.width / 2; width: parent.width / 2; height: parent.height; color: "#1e1e1e" }
                            Rectangle { x: 12; y: 12; width: 54; height: 34; radius: 4; color: card.modelData.value === "dark" ? "#3a3a3c" : "#ffffff"
                                border.width: 1; border.color: "#33000000"
                                Row { x: 4; y: 4; spacing: 3
                                    Repeater { model: ["#ff5f57", "#febc2e", "#28c840"]; delegate: Rectangle { required property string modelData; width: 5; height: 5; radius: 2.5; color: modelData } } } }
                        }
                        Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                            text: card.modelData.label; color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
    Group {
        Field {
            label: "Accent colour"
            Row {
                spacing: 8
                Repeater {
                    model: ["blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]
                    delegate: MouseArea {
                        required property string modelData
                        width: 18; height: 18
                        onClicked: Settings.data.accent = modelData
                        Rectangle { anchors.fill: parent; radius: 9; color: Theme.accents[parent.modelData][Theme.dark ? 1 : 0] }
                        Rectangle { visible: Settings.data.accent === parent.modelData; anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: "#ffffff" }
                    }
                }
            }
        }
    }
}
