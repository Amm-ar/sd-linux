pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.modules.common

// Under labwc (the macOS-style session) apps follow the shell's scheme: GTK, Firefox, Qt, labwc's title bars and
// kitty, by scripts/apps/inir-mac-appearance. Light and Ink read light, as IrisStyle.light has them.
Singleton {
    id: root

    readonly property bool on: CompositorService.isLabwc && Plugins.active === "iris"
    readonly property string mode: IrisStyle.light ? "light" : "dark"
    property string applied: ""

    onModeChanged: root.schedule()
    onOnChanged: root.schedule()
    Component.onCompleted: root.schedule()

    function schedule(): void { if (root.on) settle.restart() }
    // A scheme dragged through its choices settles first; one run then.
    Timer {
        id: settle
        interval: 400
        onTriggered: {
            if (!root.on || root.applied === root.mode) return
            root.applied = root.mode
            Quickshell.execDetached([Quickshell.shellPath("scripts/apps/inir-mac-appearance"), root.mode])
        }
    }
}
