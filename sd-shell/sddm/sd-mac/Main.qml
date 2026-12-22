import QtQuick 2.15
import QtQuick.Effects
import SddmComponents 2.0

// The login screen as macOS Sonoma's: the wallpaper blurred, the date and a large time at the top, then at the bottom the
// user's picture, name and password field, and Sleep, Restart and Shut Down under them. The session is chosen quietly at
// the bottom left. A wrong password shakes the field.
Rectangle {
    id: root
    width: 1920; height: 1080
    color: "#000000"
    readonly property string font: "Inter"
    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property bool failed: false
    property bool busy: false

    function userAt(i, role) { return userModel.data(userModel.index(i, 0), role) }
    readonly property string userName: String(root.userAt(root.userIndex, Qt.UserRole + 1) ?? "")
    readonly property string realName: String(root.userAt(root.userIndex, Qt.UserRole + 2) ?? "")
    readonly property string userIcon: String(root.userAt(root.userIndex, Qt.UserRole + 4) ?? "")
    function login() { root.busy = true; root.failed = false; sddm.login(root.userName, password.text, root.sessionIndex) }

    Connections {
        target: sddm
        function onLoginFailed() { root.busy = false; root.failed = true; password.text = ""; shake.restart(); password.forceActiveFocus() }
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.width / 3, root.height / 3)
        visible: false
    }
    MultiEffect { anchors.fill: parent; source: wallpaper; blurEnabled: true; blur: 1; blurMax: 40; brightness: -0.06 }

    Column {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: root.height * 0.08 }
        Text { id: date; anchors.horizontalCenter: parent.horizontalCenter; color: "#e6ffffff"; font.family: root.font; font.pixelSize: root.height * 0.024; font.weight: Font.DemiBold }
        Text { id: time; anchors.horizontalCenter: parent.horizontalCenter; color: "#e6ffffff"; font.family: root.font; font.pixelSize: root.height * 0.11; font.weight: Font.Bold }
        Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
            onTriggered: { const now = new Date(); date.text = Qt.formatDate(now, "dddd d MMMM"); time.text = Qt.formatTime(now, "HH:mm") } }
    }

    Column {
        id: login
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.height * 0.13 }
        anchors.horizontalCenterOffset: shakeX
        property real shakeX: 0
        spacing: 12
        SequentialAnimation {
            id: shake
            loops: 2
            NumberAnimation { target: login; property: "shakeX"; to: -14; duration: 50 }
            NumberAnimation { target: login; property: "shakeX"; to: 14; duration: 80 }
            NumberAnimation { target: login; property: "shakeX"; to: 0; duration: 50 }
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 76; height: 76
            Rectangle { anchors.fill: parent; radius: 38; color: "#40ffffff" }
            Image { id: face; anchors.fill: parent; source: root.userIcon; sourceSize: Qt.size(152, 152)
                fillMode: Image.PreserveAspectCrop; visible: false; layer.enabled: true }
            Rectangle { id: round; anchors.fill: parent; radius: 38; visible: false; layer.enabled: true }
            MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: round; visible: face.status === Image.Ready }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.realName || root.userName
            color: "#ffffff"; font.family: root.font; font.pixelSize: 17; font.weight: Font.DemiBold
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 230; height: 32; radius: 16
            color: "#40ffffff"; border.width: 1; border.color: "#33ffffff"
            TextInput {
                id: password
                anchors { fill: parent; leftMargin: 16; rightMargin: 36 }
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password; passwordCharacter: "●"
                color: "#ffffff"; font.family: root.font; font.pixelSize: 14
                focus: true; enabled: !root.busy
                onTextChanged: root.failed = false
                Keys.onReturnPressed: root.login()
                Keys.onEnterPressed: root.login()
                Text { visible: password.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                    text: root.failed ? "Wrong Password" : "Enter Password"; color: "#b3ffffff"; font: password.font }
            }
            MouseArea {
                visible: password.text.length > 0
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                width: 24; height: 24
                onClicked: root.login()
                Rectangle { anchors.fill: parent; radius: 12; color: "#59ffffff" }
                Text { anchors.centerIn: parent; text: "→"; color: "#ffffff"; font.pixelSize: 15; font.weight: Font.Bold }
            }
        }
    }

    Row {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: root.height * 0.035 }
        spacing: 46
        Repeater {
            model: [{ label: "Sleep", glyph: "☾", run: () => sddm.suspend(), on: sddm.canSuspend },
                    { label: "Restart", glyph: "↻", run: () => sddm.reboot(), on: sddm.canReboot },
                    { label: "Shut Down", glyph: "⏻", run: () => sddm.powerOff(), on: sddm.canPowerOff }]
            delegate: MouseArea {
                required property var modelData
                visible: modelData.on
                width: 64; height: 62
                onClicked: modelData.run()
                hoverEnabled: true
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 38; height: 38; radius: 19
                    color: parent.containsMouse ? "#66ffffff" : "#40ffffff"
                    Text { anchors.centerIn: parent; text: parent.parent.modelData.glyph; color: "#ffffff"; font.pixelSize: 18 } }
                Text { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom } text: parent.modelData.label
                    color: "#e6ffffff"; font.family: root.font; font.pixelSize: 12 }
            }
        }
    }

    // The session, chosen quietly in the corner
    MouseArea {
        anchors { left: parent.left; bottom: parent.bottom; margins: 24 }
        width: sessionName.implicitWidth + 24; height: 28
        onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessionModel.rowCount()
        Rectangle { anchors.fill: parent; radius: 14; color: "#33ffffff" }
        Text {
            id: sessionName
            anchors.centerIn: parent
            text: String(sessionModel.data(sessionModel.index(root.sessionIndex, 0), Qt.UserRole + 4) ?? "")
            color: "#e6ffffff"; font.family: root.font; font.pixelSize: 12
        }
    }

    Component.onCompleted: password.forceActiveFocus()
}
