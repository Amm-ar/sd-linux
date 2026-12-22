import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.bar

// The Dock: pinned apps, then the others open, a dot under each open one. A click opens, brings forward, or puts away;
// an app opening bounces until its window shows; the name shows over the icon under the pointer; right-click for its menu.
PanelWindow {
    id: dock
    required property ShellScreen modelData
    screen: modelData
    WlrLayershell.namespace: "sd-shell:dock"
    anchors { bottom: true }
    readonly property int icon: Settings.data.dockIconSize
    readonly property int pad: 6
    // Room above the plate for the name label and the bounce; only the plate takes clicks, and windows stop at it.
    readonly property int headroom: 44
    readonly property int body: dock.icon + 2 * dock.pad + Settings.data.dockGap
    implicitWidth: Math.max(plate.width, 200)
    implicitHeight: dock.body + dock.headroom
    exclusiveZone: dock.body
    mask: Region { item: plate }
    property string launching: ""
    property string hovered: ""
    property real hoveredX: 0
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
            // The plate sits centred on the screen (its window may be wider than it).
            const first = (dock.screen.width - plate.width) / 2 + dock.pad + dock.slot + 13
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
        y: dock.headroom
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
                    property real lift: 0
                    SequentialAnimation on lift {
                        id: bounce
                        running: false
                        loops: 3
                        NumberAnimation { to: 16; duration: 220; easing.type: Easing.OutQuad }
                        NumberAnimation { to: 0; duration: 220; easing.type: Easing.InQuad }
                    }
                    onRunningChanged: if (slot.running && bounce.running) { bounce.stop(); slot.lift = 0 }
                    MouseArea {
                        id: hit
                        visible: !slot.divider
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onContainsMouseChanged: if (containsMouse) { dock.hovered = slot.launchpad ? "Launchpad" : Apps.nameOf(slot.modelData)
                            dock.hoveredX = slot.mapToItem(dock.contentItem, slot.width / 2, 0).x } else if (dock.hovered) dock.hovered = ""
                        onClicked: mouse => {
                            dock.hovered = ""
                            if (slot.launchpad) { Shell.launchpadOpen = !Shell.launchpadOpen; return }
                            if (mouse.button === Qt.RightButton) { Shell.toggleMenu("dock:" + slot.modelData); return }
                            if (!slot.running) bounce.restart()
                            Apps.activate(slot.modelData)
                        }
                        Image {
                            y: -slot.lift
                            width: parent.width; height: parent.height
                            source: slot.divider ? "" : slot.launchpad ? Quickshell.iconPath("launchpad", "view-app-grid") : Apps.iconOf(slot.modelData)
                            sourceSize: Qt.size(dock.icon * 2, dock.icon * 2)
                            smooth: true
                            scale: hit.pressed ? 0.88 : 1
                            Behavior on scale { NumberAnimation { duration: 90 } }
                        }
                    }
                    Menu {
                        id: appMenu
                        key: "dock:" + slot.modelData
                        opener: slot
                        above: true
                        rows: {
                            if (slot.divider || slot.launchpad) return []
                            const id = slot.modelData
                            const wins = Apps.windowsOf(id)
                            const pinned = dock.pinned.some(p => p.toLowerCase() === id.toLowerCase())
                            const rows = [{ header: Apps.nameOf(id) }]
                            for (const w of wins) rows.push({ text: w.title || Apps.nameOf(id), checked: w.activated,
                                action: () => { if (w.minimized) w.minimized = false; w.activate() } })
                            if (wins.length > 0) rows.push({ separator: true })
                            rows.push({ text: "Keep in Dock", checked: pinned, action: () => Settings.data.pinned = pinned
                                ? dock.pinned.filter(p => p.toLowerCase() !== id.toLowerCase()) : dock.pinned.concat([id]) })
                            rows.push({ separator: true }, { text: wins.length > 0 ? "New Window" : "Open", action: () => Apps.launch(id) })
                            if (wins.length > 0) rows.push({ text: "Quit", action: () => wins.forEach(w => w.close()) })
                            return rows
                        }
                    }
                    Rectangle {
                        visible: slot.running && Settings.data.dockDots
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 1
                        width: 4; height: 4; radius: 2
                        color: Theme.textSecondary
                    }
                }
            }
        }
    }

    // The app's name over the icon under the pointer, as the Mac shows it
    Rectangle {
        visible: dock.hovered.length > 0
        x: Math.round(dock.hoveredX - width / 2)
        y: dock.headroom - height - 8
        width: name.implicitWidth + 20; height: 24; radius: 6
        color: Theme.popover; border.width: 1; border.color: Theme.hairline
        Text { id: name; anchors.centerIn: parent; text: dock.hovered; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize }
    }
}
