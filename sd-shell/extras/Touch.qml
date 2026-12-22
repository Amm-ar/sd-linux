pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// The touchscreen's gestures (bin/sd-gestures reads them, apps still get every touch), doing what the Mac's trackpad
// gestures do: from the right edge Notification Center, the top right Control Center, the top Spotlight, a pinch or three
// fingers up Launchpad, three fingers down puts everything away.
Singleton {
    id: root
    property string device: ""
    Process {
        id: find
        running: true
        command: ["sh", "-c", "for d in /dev/input/event*; do udevadm info -q property -n \"$d\" 2>/dev/null | grep -q '^ID_INPUT_TOUCHSCREEN=1' && [ -r \"$d\" ] && echo \"$d\" && break; done; true"]
        stdout: StdioCollector { onStreamFinished: root.device = text.trim() }
    }
    Process {
        id: reader
        running: root.device.length > 0
        command: [Quickshell.shellDir + "/bin/sd-gestures", root.device, "medium", "0"]
        stdout: SplitParser { onRead: line => root.act(String(line).trim()) }
        onExited: again.restart()
    }
    // The touchscreen gone (asleep, unplugged): looked for again, without hurry.
    Timer { id: again; interval: 5000; onTriggered: { root.device = ""; find.running = true } }
    function act(gesture: string): void {
        switch (gesture) {
        case "edgeRight": Shell.openOnly("notifications"); break
        case "edgeTopRight": Shell.openOnly("control"); break
        case "edgeTop": Shell.spotlightOpen = true; break
        case "pinch3": case "pinch4": case "swipeUp": case "edgeBottom": Shell.launchpadOpen = true; break
        case "swipeDown": Shell.launchpadOpen = false; Shell.spotlightOpen = false; Shell.openOnly(""); break
        }
    }
}
