import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.core

// The password prompt for system changes (polkit), as a Mac asks: a lock, who wants what, the user's name and a
// password field, Cancel and OK. A wrong password shakes it.
Scope {
    id: root
    readonly property var flow: agent.flow
    property bool shaking: false

    PolkitAgent {
        id: agent
        onAuthenticationRequestStarted: {
            const users = root.flow.identities.filter(i => !i.isGroup)
            const me = Quickshell.env("USER")
            const mine = users.find(i => i.string === me) ?? users[0]
            if (mine && root.flow.selectedIdentity !== mine) root.flow.selectedIdentity = mine
            password.text = ""
        }
    }
    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed(): void { password.text = ""; shake.restart() }
    }

    PanelWindow {
        visible: agent.isActive
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "sd-shell:auth"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        anchors { top: true; bottom: true; left: true; right: true }
        Rectangle { anchors.fill: parent; color: "#33000000" }

        Rectangle {
            id: dialog
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: shakeOffset
            property real shakeOffset: 0
            width: 300
            height: column.implicitHeight + 40
            radius: 14
            color: Theme.popover
            border.width: 1
            border.color: Theme.hairline
            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation { target: dialog; property: "shakeOffset"; to: -12; duration: 50 }
                NumberAnimation { target: dialog; property: "shakeOffset"; to: 12; duration: 80 }
                NumberAnimation { target: dialog; property: "shakeOffset"; to: 0; duration: 50 }
            }
            Column {
                id: column
                anchors { top: parent.top; topMargin: 20; left: parent.left; right: parent.right; leftMargin: 20; rightMargin: 20 }
                spacing: 10
                Symbol { anchors.horizontalCenter: parent.horizontalCenter; text: "lock"; size: 44; fill: 1; color: Theme.textSecondary }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: {
                        const m = String(root.flow?.message ?? "").trim()
                        return m.length > 0 ? m : "An app wants to make changes."
                    }
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize; font.weight: Font.Bold
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: root.flow?.supplementaryIsError ? String(root.flow.supplementaryMessage) : "Enter your password to allow this."
                    color: root.flow?.supplementaryIsError ? Theme.red : Theme.textSecondary
                    font.family: Theme.font; font.pixelSize: Theme.smallSize + 1
                }
                Rectangle {
                    width: parent.width; height: 26; radius: 6
                    color: Theme.grouped; border.width: 1; border.color: Theme.hairline
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; x: 8
                        text: String(root.flow?.selectedIdentity?.string ?? Quickshell.env("USER"))
                        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.textSize
                    }
                }
                Rectangle {
                    width: parent.width; height: 26; radius: 6
                    color: Theme.grouped; border.width: 2; border.color: password.activeFocus ? Theme.accent : Theme.hairline
                    TextInput {
                        id: password
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize
                        focus: agent.isActive
                        Keys.onReturnPressed: ok.clicked(null)
                        Keys.onEscapePressed: root.flow?.cancelAuthenticationRequest()
                        Text {
                            visible: password.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(root.flow?.inputPrompt ?? "").replace(/:\s*$/, "") || "Password"
                            color: Theme.textTertiary; font: password.font
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    MouseArea {
                        width: 80; height: 26
                        onClicked: root.flow?.cancelAuthenticationRequest()
                        Rectangle { anchors.fill: parent; radius: 6; color: Theme.grouped; border.width: 1; border.color: Theme.hairline }
                        Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize }
                    }
                    MouseArea {
                        id: ok
                        width: 80; height: 26
                        onClicked: if (root.flow?.isResponseRequired) root.flow.submit(password.text)
                        Rectangle { anchors.fill: parent; radius: 6; color: Theme.accent }
                        Text { anchors.centerIn: parent; text: "OK"; color: "#ffffff"; font.family: Theme.font; font.pixelSize: Theme.textSize; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }
}
