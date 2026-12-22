import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Clipboard history (Super+V), in Spotlight's manner: what was copied, newest first, from cliphist; type to narrow it,
// Return or a click copies it back. Esc or a click outside closes it.
Scope {
    id: root
    property bool open: false
    property var entries: []   // { id, text }
    property string query: ""
    property int current: 0
    readonly property var shown: root.entries.filter(e => !root.query || e.text.toLowerCase().includes(root.query.toLowerCase())).slice(0, 12)
    IpcHandler {
        target: "clipboard"
        function toggle(): void { root.open = !root.open }
    }
    onOpenChanged: if (open) { root.query = ""; root.current = 0; list.running = true }
    Process {
        id: list
        command: ["cliphist", "list"]
        stdout: StdioCollector { onStreamFinished: root.entries = text.split("\n").filter(l => l).slice(0, 200).map(l => {
            const tab = l.indexOf("\t")
            return { id: l.slice(0, tab), text: l.slice(tab + 1) }
        }) }
    }
    function pick(i: int): void {
        const e = root.shown[i]
        if (!e) return
        root.open = false
        Quickshell.execDetached(["sh", "-c", "printf '%s\\t\\n' \"$1\" | cliphist decode | wl-copy", "sd-clip", e.id])
    }
    PanelWindow {
        visible: root.open
        screen: Quickshell.screens[0]
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "sd-shell:clipboard"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        onVisibleChanged: if (visible) field.forceActiveFocus()
        MouseArea { anchors.fill: parent; onClicked: root.open = false }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.22)
            width: 600; height: 48 + rows.height + 1
            radius: 14; color: Theme.popover; border.width: 1; border.color: Theme.hairline
            MouseArea { anchors.fill: parent }
            Symbol { x: 14; y: 12; text: "content_paste"; size: 22; color: Theme.textSecondary }
            TextInput {
                id: field
                x: 46; width: parent.width - 60; height: 48
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; font.family: Theme.font; font.pixelSize: 18
                onTextChanged: { root.query = text; root.current = 0 }
                Keys.onEscapePressed: root.open = false
                Keys.onReturnPressed: root.pick(root.current)
                Keys.onDownPressed: root.current = Math.min(root.shown.length - 1, root.current + 1)
                Keys.onUpPressed: root.current = Math.max(0, root.current - 1)
                Text { visible: field.text.length === 0; anchors.verticalCenter: parent.verticalCenter
                    text: root.entries.length ? "Clipboard History" : "Nothing copied yet"; color: Theme.textTertiary; font: field.font }
            }
            Column {
                id: rows
                y: 49; width: parent.width
                topPadding: root.shown.length ? 6 : 0; bottomPadding: root.shown.length ? 6 : 0
                Repeater {
                    model: root.shown
                    delegate: MouseArea {
                        required property var modelData
                        required property int index
                        width: rows.width; height: 30
                        hoverEnabled: true
                        onEntered: root.current = index
                        onClicked: root.pick(index)
                        Rectangle { anchors { fill: parent; leftMargin: 6; rightMargin: 6 } radius: 6; color: root.current === parent.index ? Theme.accent : "transparent" }
                        Text { x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                            textFormat: Text.PlainText; text: parent.modelData.text.replace(/\s+/g, " ")
                            color: root.current === parent.index ? "#ffffff" : Theme.text; font.family: Theme.font; font.pixelSize: 13 }
                    }
                }
            }
        }
    }
}
