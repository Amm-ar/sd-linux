pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.iris.style

// Minimize, maximize and close on the current window itself: a small tab grown out of its top edge, in the gap niri
// leaves above it, so it never covers what the app shows. Under the windows, so one floating there passes over it.
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        readonly property string output: win.modelData?.name ?? ""
        readonly property var spot: GlobalStates.screenLocked ? null : IrisWindowSpot.on(win.output)?.mode === "tab" ? IrisWindowSpot.on(win.output) : null
        readonly property string mark: win.spot ? [win.spot.id, win.spot.x, win.spot.y, win.spot.width].join(" ") : ""
        property var shown: null // where it stands, once the window has come to rest there
        property bool out: false
        readonly property real shoulder: Math.round(8 * IrisStyle.density)
        readonly property real corner: Math.round(9 * IrisStyle.density)

        onMarkChanged: { win.out = false; settle.restart() }
        Component.onCompleted: settle.restart()
        Timer {
            id: settle
            interval: 320 // niri's own move takes about this long
            onTriggered: {
                win.shown = win.spot
                win.out = win.spot !== null
            }
        }

        screen: win.modelData
        visible: win.shown !== null && (win.out || tab.y < tab.height)
        color: "transparent"
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        WlrLayershell.namespace: "quickshell:iris-window-tab"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        anchors { top: true; left: true }
        implicitWidth: row.implicitWidth + win.shoulder * 2 + 8
        implicitHeight: Math.max(18, Math.min(Math.round(21 * IrisStyle.density), IrisWindowSpot.gaps - 3))
        margins.left: (win.shown?.x ?? 0) + (win.shown?.width ?? 0) - win.implicitWidth - 12 // clear of the rounded corner
        margins.top: (win.shown?.y ?? 0) - win.implicitHeight
        mask: Region { item: win.out ? tab : null }

        Item {
            id: tab
            width: parent.width
            height: parent.height
            y: win.out ? 0 : tab.height
            Behavior on y { NumberAnimation { duration: IrisStyle.duration(win.out ? 220 : 110); easing.type: Easing.OutCubic } }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: IrisStyle.surface
                    strokeWidth: -1
                    startX: 0; startY: tab.height
                    PathQuad { x: win.shoulder; y: tab.height - win.shoulder; controlX: win.shoulder; controlY: tab.height }
                    PathLine { x: win.shoulder; y: win.corner }
                    PathQuad { x: win.shoulder + win.corner; y: 0; controlX: win.shoulder; controlY: 0 }
                    PathLine { x: tab.width - win.shoulder - win.corner; y: 0 }
                    PathQuad { x: tab.width - win.shoulder; y: win.corner; controlX: tab.width - win.shoulder; controlY: 0 }
                    PathLine { x: tab.width - win.shoulder; y: tab.height - win.shoulder }
                    PathQuad { x: tab.width; y: tab.height; controlX: tab.width - win.shoulder; controlY: tab.height }
                }
            }
            Row {
                id: row
                anchors.centerIn: parent
                height: parent.height
                IrisWindowButton {
                    height: parent.height
                    glyph: "remove"
                    name: Translation.tr("Minimize")
                    onPressed: MinimizedWindows.minimize(win.shown.id)
                }
                IrisWindowButton {
                    height: parent.height
                    glyph: "crop_square"
                    name: Translation.tr("Maximize")
                    onPressed: NiriService.maximizeWindow(win.shown.id)
                }
                IrisWindowButton {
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
}
