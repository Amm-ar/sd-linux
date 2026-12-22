import QtQuick
import QtQuick.Effects
import Quickshell
import qs.core
import qs.settings

// Users & Groups: your picture and the name the desktop shows.
Column {
    spacing: 20
    Item {
        width: parent.width; height: 120
        Rectangle {
            id: frame
            anchors.horizontalCenter: parent.horizontalCenter
            width: 90; height: 90; radius: 45; color: Theme.hairline
            Image { id: face; anchors.fill: parent; source: "file://" + Quickshell.env("HOME") + "/.face"; sourceSize: Qt.size(180, 180)
                fillMode: Image.PreserveAspectCrop; visible: false; layer.enabled: true; cache: false }
            Rectangle { id: round; anchors.fill: parent; radius: 45; visible: false; layer.enabled: true }
            MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: round }
        }
        Text { anchors { horizontalCenter: parent.horizontalCenter; top: frame.bottom; topMargin: 6 } text: Account.name
            color: Theme.text; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Bold }
    }
    Group {
        Field { label: "Name"; detail: "As the menu bar, the lock screen and Settings show it"
            Rectangle { width: 200; height: 24; radius: 6; color: Theme.content; border.width: 1; border.color: Theme.hairline
                TextInput { anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter
                    text: Account.name; color: Theme.text; font.family: Theme.font; font.pixelSize: 13
                    onEditingFinished: Settings.data.userName = text.trim() === Account.fullName ? "" : text.trim() } } }
        Field { label: "Account name"; Value { text: Account.login } }
        Field { label: "Picture"; detail: "~/.face"; Value { text: "Your login picture" } }
    }
}
