pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.iris.style

// The buttons inside the current window: all three in a terminal's empty margin, or one over the minimize an app draws
// itself. It stays mapped, and first, so everything the shell opens is above it.
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        readonly property string output: win.modelData?.name ?? ""
        readonly property var spot: {
            const spot = GlobalStates.screenLocked ? null : IrisWindowSpot.on(win.output)
            return spot && spot.mode !== "tab" ? spot : null
        }
        readonly property string mark: win.spot ? [win.spot.id, win.spot.x, win.spot.y, win.spot.width].join(" ") : ""
        property var shown: null
        property bool out: false
        readonly property bool all: win.shown?.mode === "inside"

        onMarkChanged: { win.out = false; settle.restart() }
        Component.onCompleted: settle.restart()
        Timer {
            id: settle
            interval: 320 // niri's own move takes about this long
            onTriggered: {
                if (win.spot) win.shown = win.spot
                win.out = win.spot !== null
            }
        }

        screen: win.modelData
        color: "transparent"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        WlrLayershell.namespace: "quickshell:iris-window-inside"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        anchors { top: true; left: true }
        implicitWidth: win.all ? Math.ceil(row.implicitWidth) : 26
        implicitHeight: 26
        margins.left: !win.shown ? 0 : win.shown.x + win.shown.width - (win.all ? win.implicitWidth + 8 : win.shown.at.right + 13)
        margins.top: !win.shown ? 0 : win.shown.y + (win.all ? 4 : win.shown.at.top - 13)
        mask: Region { item: win.out ? row : nothing }
        Item { id: nothing; width: 0; height: 0 }

        Row {
            id: row
            height: parent.height
            opacity: win.out ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: IrisStyle.duration(win.out ? 200 : 60); easing.type: Easing.OutCubic } }
            IrisWindowButton {
                width: win.all ? implicitWidth : 26
                height: parent.height
                bare: !win.all
                glyph: "remove"
                name: Translation.tr("Minimize")
                onPressed: MinimizedWindows.minimize(win.shown.id)
            }
            IrisWindowButton {
                visible: win.all
                height: parent.height
                glyph: "crop_square"
                name: Translation.tr("Maximize")
                onPressed: NiriService.maximizeWindow(win.shown.id)
            }
            IrisWindowButton {
                visible: win.all
                height: parent.height
                glyph: "close"
                danger: true
                name: Translation.tr("Close")
                // Asks first when Close confirmation is on, as Mod+Q does.
                onPressed: Quickshell.execDetached([Quickshell.shellPath("scripts/inir"), "closeConfirm", "triggerWindow", String(win.shown.id), win.shown.appId])
            }
        }
    }
}
