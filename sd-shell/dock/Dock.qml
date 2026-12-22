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
    readonly property var items: dock.pinned.concat(dock.openIds.length > 0 ? ["|"].concat(dock.openIds) : [])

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
                    readonly property bool running: !divider && Apps.windowsOf(modelData).length > 0
                    width: divider ? 9 : dock.icon
                    height: dock.icon
                    Rectangle { visible: slot.divider; anchors.centerIn: parent; width: 1; height: dock.icon * 0.7; color: Theme.hairline }
                    MouseArea {
                        id: hit
                        visible: !slot.divider
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Apps.activate(slot.modelData)
                        Image {
                            anchors.fill: parent
                            source: slot.divider ? "" : Apps.iconOf(slot.modelData)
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
