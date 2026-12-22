import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// The app switcher, as the Mac's Command-Tab: the open apps' icons in a row on a panel in the middle of the screen, the
// latest first, the name under the chosen one. Tab (or the arrows) moves on, Shift goes back, Q quits the chosen app,
// Esc lets it be; letting go of the key held (Super or Alt), Return or a click brings the chosen app forward.
Scope {
    id: root
    property bool open: false
    property var apps: []
    property int chosen: 0
    property string held: "super"   // the key that opened it, whose release chooses

    function step(by: int, key: string): void {
        if (!root.open) {
            root.apps = Apps.openApps
            if (root.apps.length === 0) return
            root.held = key || "super"
            root.chosen = root.apps.length > 1 ? (by > 0 ? 1 : root.apps.length - 1) : 0
            root.open = true
            return
        }
        root.chosen = (root.chosen + by + root.apps.length) % root.apps.length
    }
    // The release of the held key, read from the keyboards themselves (bin/sd-held): a quick Super-Tab is over before
    // this window has the keyboard, and then switches at once, as a Mac's does.
    Process {
        running: root.open
        command: [Quickshell.shellDir + "/bin/sd-held", root.held]
        stdout: SplitParser { onRead: line => { if (line === "up") root.choose() } }
    }
    function choose(): void {
        if (!root.open) return
        root.open = false
        const id = root.apps[root.chosen]
        if (id) Apps.bringForward(id)
    }
    function quit(): void {
        const id = root.apps[root.chosen]
        Apps.windowsOf(id).forEach(w => w.close())
        root.apps = root.apps.filter(a => a !== id)
        if (root.apps.length === 0) { root.open = false; return }
        root.chosen = Math.min(root.chosen, root.apps.length - 1)
    }
    IpcHandler {
        target: "switcher"
        /// The next app (the key held: super or alt)
        function next(key: string): void { root.step(1, key) }
        /// The app before
        function previous(key: string): void { root.step(-1, key) }
    }

    PanelWindow {
        visible: root.open
        screen: Quickshell.screens[0]
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "sd-shell:switcher"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        onVisibleChanged: if (visible) keys.forceActiveFocus()
        MouseArea { anchors.fill: parent; onClicked: root.open = false }

        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const shift = (event.modifiers & Qt.ShiftModifier) !== 0
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) root.step(shift || event.key === Qt.Key_Backtab ? -1 : 1, root.held)
                else if (event.key === Qt.Key_QuoteLeft || event.key === Qt.Key_AsciiTilde) root.step(-1, root.held)   // Command-` goes back
                else if (event.key === Qt.Key_Right) root.step(1, root.held)
                else if (event.key === Qt.Key_Left) root.step(-1, root.held)
                else if (event.key === Qt.Key_Q) root.quit()
                else if (event.key === Qt.Key_Escape) root.open = false
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.choose()
                event.accepted = true
            }
            Keys.onReleased: event => {
                const superKeys = [Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Meta]
                const altKeys = [Qt.Key_Alt, Qt.Key_AltGr]
                if ((root.held === "alt" ? altKeys : superKeys).includes(event.key)) root.choose()
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: row.width + 24
            height: 136
            radius: 22
            color: Theme.dark ? "#e62c2c2e" : "#e6f6f6f6"
            border.width: 1
            border.color: Theme.hairline
            MouseArea { anchors.fill: parent }
            Row {
                id: row
                x: 12; y: 12
                Repeater {
                    model: root.apps
                    delegate: MouseArea {
                        id: tile
                        required property string modelData
                        required property int index
                        width: 112; height: 112
                        hoverEnabled: true
                        onEntered: root.chosen = tile.index
                        onClicked: { root.chosen = tile.index; root.choose() }
                        Rectangle {
                            anchors.fill: parent; radius: 14
                            color: root.chosen === tile.index ? (Theme.dark ? "#26ffffff" : "#1a000000") : "transparent"
                        }
                        Image {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 10; width: 80; height: 80
                            source: Apps.iconOf(tile.modelData)
                            sourceSize: Qt.size(160, 160)
                        }
                        Text {
                            visible: root.chosen === tile.index
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                            width: parent.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: Apps.nameOf(tile.modelData)
                            color: Theme.text; font.family: Theme.font; font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }
}
