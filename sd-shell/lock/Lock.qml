import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.core

// The lock screen as macOS Sonoma has it: the wallpaper blurred, the date and a large time at the top, the user's
// picture, name and password field at the bottom. The password is checked by PAM (/etc/pam.d/login); a wrong one shakes.
// Locked by `sd-shell-ipc lock now` (labwc's key, the system menu, and logind's lock signal through bin/sd-idle).
Scope {
    id: root
    property string typed: ""
    property bool failed: false

    IpcHandler {
        target: "lock"
        function now(): void { lock.locked = true }
        function isLocked(): bool { return lock.locked }
        /// True once the lock surface is on screen (for "lock before sleep" to wait on)
        function isSecure(): bool { return lock.secure }
    }

    // The password, checked at once on Enter (pam/password).
    PamContext {
        id: pam
        configDirectory: Quickshell.shellDir + "/pam"
        config: "password"
        onPamMessage: if (pam.responseRequired) pam.respond(root.typed)
        onCompleted: result => {
            root.typed = ""
            if (result === PamResult.Success) root.unlock()
            else root.failed = true
        }
    }
    // The fingerprint at the same time, as Touch ID (pam/fingerprint); tried again while the screen stays locked.
    property int fingerTries: 0
    PamContext {
        id: finger
        configDirectory: Quickshell.shellDir + "/pam"
        config: "fingerprint"
        onCompleted: result => {
            if (result === PamResult.Success) { root.unlock(); return }
            if (lock.locked && root.fingerTries < 5) { root.fingerTries++; fingerAgain.restart() }
        }
    }
    Timer { id: fingerAgain; interval: 800; onTriggered: if (lock.locked && !finger.active) finger.start() }
    function unlock(): void {
        if (finger.active) finger.abort()
        lock.locked = false
    }
    Connections {
        target: lock
        function onLockedChanged(): void {
            if (!lock.locked) return
            root.failed = false
            root.fingerTries = 0
            if (!finger.active) finger.start()
        }
    }

    WlSessionLock {
        id: lock
        locked: false
        WlSessionLockSurface {
            id: surface
            color: "#000000"
            SystemClock { id: clock; precision: SystemClock.Minutes }
            Image {
                id: wallpaper
                anchors.fill: parent
                source: Settings.data.wallpaper ? "file://" + Settings.data.wallpaper : ""
                sourceSize: Qt.size(surface.width / 3, surface.height / 3)
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect { anchors.fill: parent; source: wallpaper; blurEnabled: true; blur: 1; blurMax: 40; brightness: -0.08 }

            Column {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: parent.height * 0.08 }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.date, "dddd d MMMM")
                    color: "#e6ffffff"; font.family: Theme.font; font.pixelSize: 22; font.weight: Font.DemiBold
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(clock.date, Settings.data.clock24 ? "HH:mm" : "h:mm")
                    color: "#e6ffffff"; font.family: Theme.font; font.pixelSize: 110; font.weight: Font.Bold
                }
            }

            Column {
                id: login
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.1 }
                anchors.horizontalCenterOffset: shakeX
                property real shakeX: 0
                spacing: 10
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64; height: 64; radius: 32
                    color: "#40ffffff"
                    clip: true
                    Image {
                        id: face
                        anchors.fill: parent
                        source: "file://" + Quickshell.env("HOME") + "/.face"
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                        layer.enabled: true
                    }
                    Rectangle { id: round; anchors.fill: parent; radius: 32; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: round }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Quickshell.env("USER").charAt(0).toUpperCase() + Quickshell.env("USER").slice(1)
                    color: "#ffffff"; font.family: Theme.font; font.pixelSize: 15; font.weight: Font.DemiBold
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 220; height: 30; radius: 15
                    color: "#40ffffff"
                    border.width: 1; border.color: "#33ffffff"
                    TextInput {
                        id: password
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        color: "#ffffff"; font.family: Theme.font; font.pixelSize: 13
                        focus: true
                        enabled: !pam.active
                        onTextChanged: root.failed = false
                        Keys.onReturnPressed: { root.typed = text; text = ""; pam.start() }
                        Text {
                            visible: password.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.failed ? "Wrong Password" : finger.active ? "Touch ID or Enter Password" : "Enter Password"
                            color: "#b3ffffff"; font: password.font
                        }
                    }
                }
                SequentialAnimation on shakeX {
                    running: root.failed
                    loops: 2
                    NumberAnimation { to: -14; duration: 50 }
                    NumberAnimation { to: 14; duration: 80 }
                    NumberAnimation { to: 0; duration: 50 }
                }
            }
        }
    }
}
