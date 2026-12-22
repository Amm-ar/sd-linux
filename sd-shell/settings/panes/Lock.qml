import QtQuick
import Quickshell
import qs.core
import qs.settings

// Lock Screen: when it locks by itself, and locking now.
Column {
    spacing: 20
    Group {
        Field { label: "Lock the screen when inactive for"
            Choice { choices: [{ label: "2 min", value: 2 }, { label: "5 min", value: 5 }, { label: "10 min", value: 10 },
                    { label: "30 min", value: 30 }, { label: "Never", value: 0 }]
                value: Settings.data.lockAfter; onChosen: v => Settings.data.lockAfter = v } }
        Field { label: "Lock before sleep"; detail: "Always: a sleeping computer wakes locked"; Value { text: "On" } }
        Field { label: "Unlock with the fingerprint reader"; detail: "Touch it on the lock screen, or type your password"; Value { text: "On" } }
    }
    Group {
        Field { label: "Lock Screen"; detail: "Control-Super-Q"
            Button { text: "Lock Now"; onClicked: Quickshell.execDetached([Quickshell.shellDir + "/bin/sd-shell-ipc", "lock", "now"]) } }
    }
}
