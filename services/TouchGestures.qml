pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common

// Swipes and pinches on a touchscreen (config touch.gestures), told apart by scripts/touch/inir-gestures. Niri's own
// gestures cover the touchpad only.
Singleton {
    id: root

    property string device: "" // the touchscreen's event node, empty without one
    readonly property bool available: root.device.length > 0
    readonly property var options: Config.options?.touch?.gestures
    readonly property bool running: reader.running
    property string lastAction: ""

    // What the reader can say; the top left is left alone on purpose.
    readonly property var gestures: ["swipeLeft", "swipeRight", "swipeUp", "swipeDown", "edgeTop", "edgeTopRight", "edgeBottom",
        "edgeRight", "pinch3", "pinch4"]
    readonly property var actions: ({
        windowNext: () => NiriService.focusColumnRight(),
        windowPrevious: () => NiriService.focusColumnLeft(),
        workspaceNext: () => NiriService.focusWorkspaceDown(),
        workspacePrevious: () => NiriService.focusWorkspaceUp(),
        overview: () => {
            GlobalStates.allWindowsOpen = false
            root._shell(["taskview", "toggle"])
        },
        allWindows: () => GlobalStates.allWindowsOpen = !GlobalStates.allWindowsOpen,
        launcher: () => root._shell(["overview", "toggle"]),
        dashboard: () => root._shell(["dashboard", "toggle"]),
        controls: () => root._shell(["controlPanel", "toggle"]),
        keyboard: () => root._shell(["osk", "toggle"])
    })
    function _shell(command: var): void {
        Quickshell.execDetached([Quickshell.shellPath("scripts/inir")].concat(command))
    }
    function run(action: string): void {
        if (GlobalStates.screenLocked || !Object.keys(root.actions).includes(action)) return
        root.lastAction = action
        root.actions[action]()
    }

    readonly property int turns: {
        const outputs = NiriService.outputs ?? {}
        const own = Object.keys(outputs).find(name => name.startsWith("eDP")) ?? Object.keys(outputs)[0]
        return Math.round(Number(/\d+/.exec(String(outputs[own]?.logical?.transform ?? ""))?.[0] ?? 0) / 90)
    }
    readonly property var command: {
        const o = root.options
        if (!root.available || !Config.ready || !(o?.enable ?? true)) return []
        if (!root.gestures.some(key => Object.keys(root.actions).includes(String(o?.[key] ?? "none")))) return []
        const distance = ["short", "medium", "long"].includes(o?.distance) ? o.distance : "medium"
        return [Quickshell.shellPath("scripts/touch/inir-gestures"), root.device, distance, String(root.turns)]
    }
    // A list is a new one each time it is worked out: only a real change restarts the reader.
    readonly property string _commandText: root.command.join("\n")
    on_CommandTextChanged: { reader.running = false; start.restart() }
    Timer {
        id: start
        interval: 400
        onTriggered: {
            if (root.command.length === 0) return
            reader.command = root.command
            reader.running = true
        }
    }
    Process {
        id: reader
        stdout: SplitParser {
            onRead: line => {
                const key = String(line).trim()
                if (root.gestures.includes(key)) root.run(String(root.options?.[key] ?? "none"))
            }
        }
        // The touchscreen left (suspended, unplugged): look for it again, not in a hurry.
        onExited: if (root.command.length > 0 && !start.running) again.restart()
    }
    Timer { id: again; interval: 5000; onTriggered: root.detect() }

    Component.onCompleted: root.detect()
    function detect(): void { finder.running = true }
    Process {
        id: finder
        property bool had: false
        command: ["sh", "-c", "for d in /dev/input/event*; do "
            + "udevadm info -q property -n \"$d\" 2>/dev/null | grep -q '^ID_INPUT_TOUCHSCREEN=1' && [ -r \"$d\" ] && echo \"$d\" && break; done; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.device = String(text ?? "").trim()
                finder.had = finder.had || root.available
                if (!root.available) { if (finder.had) again.restart(); return } // it was there: it will be back
                if (root.command.length > 0 && !reader.running) start.restart()
            }
        }
    }

    /// Touchscreen swipes and pinches: several fingers anywhere, one finger from an edge.
    IpcHandler {
        target: "touch"

        /// Print the touchscreen, whether gestures are read and the last action
        function status(): string {
            if (!root.available) return "no touchscreen"
            return `touchscreen ${root.device}, gestures ${reader.running ? "on" : "off"}` + (root.lastAction ? `, last ${root.lastAction}` : "")
        }
        /// Look for a touchscreen again
        function rescan(): void { root.detect() }
    }
}
