pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Who is logged in: the full name from the account (or what Settings keeps), the login name, the computer's name.
Singleton {
    id: root
    readonly property string login: Quickshell.env("USER")
    property string fullName: ""
    property string host: ""
    readonly property string name: Settings.data.userName || root.fullName || (root.login.charAt(0).toUpperCase() + root.login.slice(1))
    Process {
        running: true
        command: ["sh", "-c", "getent passwd \"$1\" | cut -d: -f5 | cut -d, -f1; cat /etc/hostname", "sd-account", root.login]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n"); root.fullName = (l[0] ?? "").trim(); root.host = (l[1] ?? "").trim() } }
    }
}
