pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common

// Keyboard, touchpad and touchscreen do nothing for two minutes, to wipe them (Lenovo's Quick Clean). The helper holds
// the devices, so they come back even if the shell ends meanwhile.
Singleton {
    id: root

    readonly property int seconds: 120
    property bool active: false
    property int left: 0
    property int holdLeft: 0 // both Ctrl keys are down: seconds until it ends
    property real _endsAt: 0
    property bool _wasAwake: false
    // No input for two minutes would dim or lock the screen meanwhile.
    onActiveChanged: {
        if (root.active) root._wasAwake = Idle.inhibit
        Idle.inhibit = root.active || root._wasAwake
    }

    function start(): void {
        if (holder.running) return
        GlobalStates.settingsOverlayOpen = false
        GlobalStates.controlPanelOpen = false
        holder.running = true
    }
    function stop(): void { holder.running = false }

    Process {
        id: holder
        command: [Quickshell.shellPath("scripts/inir-clean"), String(root.seconds)]
        stdout: SplitParser {
            onRead: line => {
                const [what, count] = String(line).trim().split(" ")
                if (what === "hold") { root.holdLeft = Number(count); return }
                if (what !== "on") return
                root._endsAt = Date.now() + root.seconds * 1000
                root.left = root.seconds
                root.active = true
            }
        }
        stderr: StdioCollector { id: complaint }
        onExited: code => {
            const ran = root.active
            root.active = false
            root.holdLeft = 0
            if (code !== 0 && !ran)
                Quickshell.execDetached(["notify-send", "-a", "iNiR", "-i", "dialog-warning", Translation.tr("Cleaning mode did not start"), complaint.text.trim()])
        }
    }
    Timer {
        interval: 250
        repeat: true
        running: root.active
        onTriggered: root.left = Math.max(0, Math.ceil((root._endsAt - Date.now()) / 1000))
    }

    /// Cleaning mode: keyboard, touchpad and touchscreen do nothing for two minutes. Holding both Ctrl keys for three
    /// seconds ends it sooner.
    ///
    /// ```kdl
    /// Mod+Alt+C { spawn "inir" "clean" "start"; }
    /// ```
    IpcHandler {
        target: "clean"
        /// Start it
        function start(): void { root.start() }
        /// End it
        function stop(): void { root.stop() }
        /// Print the seconds left, or `off`
        function status(): string { return root.active ? String(root.left) : "off" }
    }
}
