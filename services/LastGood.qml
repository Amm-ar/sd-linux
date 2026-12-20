pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Once the shell has run well for a while its files are kept; a version that can't show its panels is replaced by them.
// One that does not start at all is caught by systemd (assets/systemd/inir-rescue.conf).
Singleton {
    id: root

    readonly property int wait: Number(Quickshell.env("INIR_LAST_GOOD_WAIT") || 120)
    readonly property string script: Quickshell.shellPath("scripts/inir-last-good")
    property real _startedAt: Date.now()
    property bool broken: false

    // Later than `inir update` takes to notice and undo it by itself.
    function panelsFailed(): void { root.broken = true }
    Timer {
        interval: 90000
        running: root.broken
        onTriggered: Quickshell.execDetached(["systemctl", "--user", "start", "--no-block", "inir-rescue.service"])
    }
    Timer {
        interval: root.wait * 1000
        running: GlobalStates.desktopReady && !root.broken
        onTriggered: Quickshell.execDetached([root.script, "save", String(Math.ceil((Date.now() - root._startedAt) / 1000) + 5)])
    }
}
