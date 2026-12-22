import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// The Dock: pinned apps, then the others open, a dot under each open one. A click opens, brings forward, or puts away.
PanelWindow {
    id: dock
    required property ShellScreen modelData
    screen: modelData
    WlrLayershell.namespace: "sd-shell:dock"
    anchors { bottom: true }
    readonly property int icon: Settings.data.dockIconSize
    readonly property int pad: 6
    implicitWidth: plate.width
    implicitHeight: dock.icon + 2 * dock.pad + Settings.data.dockGap
    exclusiveZone: implicitHeight
    color: "transparent"

    readonly property var pinned: Array.from(Settings.data.pinned).map(String)
    readonly property var openIds: {
        const seen = []
        for (const w of Apps.windows) {
            const id = Apps.entryFor(w.appId)?.id || w.appId
            if (id && !seen.includes(id) && !dock.pinned.some(p => p.toLowerCase() === id.toLowerCase())) seen.push(id)
        }
        return seen
    }
    // An app carried in from Launchpad: a stand-in slides under the pointer among the pinned apps; let go, it is pinned there.
    property string incoming: ""
    property int incomingAt: -1
    readonly property var shownPinned: {
        const list = dock.pinned.filter(p => p.toLowerCase() !== dock.incoming.toLowerCase())
        if (dock.incoming && dock.incomingAt >= 0) list.splice(Math.min(dock.incomingAt, list.length), 0, dock.incoming)
        return list
    }
    readonly property var items: ["@launchpad", "|"].concat(dock.shownPinned,
        dock.openIds.length > 0 ? ["|"].concat(dock.openIds.filter(id => id.toLowerCase() !== dock.incoming.toLowerCase())) : [])
    readonly property real slot: dock.icon + 4
    Connections {
        target: Shell
        function onDockIncomingChanged(): void {
            const r = Shell.dockIncoming
            if (!r) { dock.incoming = ""; dock.incomingAt = -1; return }
            if (r.screen !== dock.screen.name) return
            // Where along the pinned apps the pointer is: they start after the Launchpad button and its divider.
            const first = (dock.screen.width - dock.width) / 2 + dock.pad + dock.slot + 13 // the Dock window sits centred
            const at = Math.max(0, Math.min(dock.pinned.filter(p => p.toLowerCase() !== r.appId.toLowerCase()).length,
                Math.round((r.x - first - dock.icon / 2) / dock.slot)))
            dock.incoming = r.appId
            dock.incomingAt = at
            if (!r.done) return
            const list = dock.pinned.filter(p => p.toLowerCase() !== r.appId.toLowerCase())
            list.splice(at, 0, r.appId)
            Settings.data.pinned = list
            dock.incoming = ""
            dock.incomingAt = -1
        }
    }

    Rectangle {
        id: plate
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: row.implicitWidth + 2 * dock.pad
        height: dock.icon + 2 * dock.pad
        radius: 16
        color: Theme.dock
        border.width: 1
        border.color: Theme.hairline
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 4
            Repeater {
                model: dock.items
                delegate: Item {
                    id: slot
                    required property string modelData
                    readonly property bool divider: modelData === "|"
                    readonly property bool launchpad: modelData === "@launchpad"
                    readonly property bool running: !divider && !launchpad && Apps.windowsOf(modelData).length > 0
                    width: divider ? 9 : dock.icon
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    height: dock.icon
                    Rectangle { visible: slot.divider; anchors.centerIn: parent; width: 1; height: dock.icon * 0.7; color: Theme.hairline }
                    MouseArea {
                        id: hit
                        visible: !slot.divider
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: slot.launchpad ? Shell.launchpadOpen = !Shell.launchpadOpen : Apps.activate(slot.modelData)
                        Image {
                            anchors.fill: parent
                            source: slot.divider ? "" : slot.launchpad ? Quickshell.iconPath("launchpad", "view-app-grid") : Apps.iconOf(slot.modelData)
                            sourceSize: Qt.size(dock.icon * 2, dock.icon * 2)
                            smooth: true
                            scale: hit.pressed ? 0.88 : 1
                            Behavior on scale { NumberAnimation { duration: 90 } }
                        }
                    }
                    Rectangle {
                        visible: slot.running
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 1
                        width: 4; height: 4; radius: 2
                        color: Theme.textSecondary
                    }
                }
            }
        }
    }
}
