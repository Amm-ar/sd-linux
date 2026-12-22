import QtQuick
import QtQuick.Effects
import Quickshell
import qs.core

// System Settings, as macOS has it: a window with a sidebar (search, the account, the panes in groups with coloured
// icons) and the chosen pane's page at the right, its title over it with back and forward.
FloatingWindow {
    id: root
    title: "System Settings"
    visible: Shell.settingsOpen
    implicitWidth: 860
    implicitHeight: 620
    minimumSize: Qt.size(720, 480)
    color: Theme.content
    onVisibleChanged: if (!visible) Shell.settingsOpen = false

    property var history: []
    property int at: -1
    function go(id: string): void {
        if (root.history[root.at] === id) return
        root.history = root.history.slice(0, root.at + 1).concat([id])
        root.at = root.history.length - 1
    }
    readonly property string pane: root.history[root.at] ?? "general"
    readonly property var paneInfo: Panes.list.find(p => p.id === root.pane) ?? Panes.list[0]
    Connections {
        target: Shell
        function onSettingsRaiseChanged(): void { root.go(Shell.settingsPane) }
    }
    Component.onCompleted: root.go(Shell.settingsPane)

    // The sidebar
    Rectangle {
        id: side
        width: 220
        height: parent.height
        color: Theme.sidebar
        Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.hairline }
        Rectangle {
            id: find
            x: 10; y: 10; width: parent.width - 20; height: 28; radius: 7
            color: Theme.dark ? "#3a3a3c" : "#dcdce0"
            Symbol { x: 7; anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 15; color: Theme.textSecondary }
            TextInput {
                id: search
                anchors { fill: parent; leftMargin: 28; rightMargin: 8 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; font.family: Theme.font; font.pixelSize: 13
                Text { visible: search.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: "Search"
                    color: Theme.textTertiary; font: search.font }
                Keys.onReturnPressed: if (shown.length > 0) root.go(shown[0].id)
            }
        }
        readonly property string q: search.text.trim().toLowerCase()
        readonly property var shown: Panes.list.filter(p => !side.q || p.title.toLowerCase().includes(side.q) || p.words.some(w => w.includes(side.q)))
        Flickable {
            anchors { top: find.bottom; topMargin: 10; left: parent.left; right: parent.right; bottom: parent.bottom }
            contentHeight: list.height + 10
            clip: true
            Column {
                id: list
                width: parent.width
                // The account
                MouseArea {
                    visible: side.q.length === 0
                    width: parent.width; height: 58
                    onClicked: root.go("users")
                    Rectangle { anchors { fill: parent; leftMargin: 8; rightMargin: 8 } radius: 7
                        color: root.pane === "users" ? Theme.accent : "transparent" }
                    Rectangle {
                        id: avatar
                        x: 16; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 20
                        color: Theme.hairline
                        Image { id: face; anchors.fill: parent; source: "file://" + Quickshell.env("HOME") + "/.face"; sourceSize: Qt.size(80, 80)
                            fillMode: Image.PreserveAspectCrop; visible: false; layer.enabled: true }
                        Rectangle { id: round; anchors.fill: parent; radius: 20; visible: false; layer.enabled: true }
                        MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: round }
                    }
                    Column {
                        anchors { left: avatar.right; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        Text { text: Account.name; color: root.pane === "users" ? "#ffffff" : Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { text: "Local Account"; color: root.pane === "users" ? "#e6ffffff" : Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
                    }
                }
                Repeater {
                    model: side.shown
                    delegate: Column {
                        id: entry
                        required property var modelData
                        required property int index
                        width: list.width
                        // A little air between macOS's groups
                        Item { width: 1; height: entry.index > 0 && side.shown[entry.index - 1].group !== entry.modelData.group && !side.q ? 10 : 0 }
                        MouseArea {
                            width: parent.width; height: 28
                            onClicked: root.go(entry.modelData.id)
                            readonly property bool chosen: root.pane === entry.modelData.id
                            Rectangle { anchors { fill: parent; leftMargin: 8; rightMargin: 8 } radius: 6
                                color: parent.chosen ? Theme.accent : "transparent" }
                            Rectangle {
                                id: tile
                                x: 16; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 5
                                color: entry.modelData.tint
                                Symbol { anchors.centerIn: parent; text: entry.modelData.glyph; size: 14; fill: 1; color: "#ffffff" }
                            }
                            Text {
                                anchors { left: tile.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                text: entry.modelData.title
                                color: parent.chosen ? "#ffffff" : Theme.text
                                font.family: Theme.font; font.pixelSize: 13
                            }
                        }
                    }
                }
            }
        }
    }

    // The page
    Item {
        anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        Row {
            id: head
            x: 16; y: 12; height: 28
            spacing: 6
            MouseArea { width: 24; height: 28; enabled: root.at > 0; onClicked: root.at--
                Symbol { anchors.centerIn: parent; text: "chevron_left"; size: 22; color: root.at > 0 ? Theme.text : Theme.textTertiary } }
            MouseArea { width: 24; height: 28; enabled: root.at < root.history.length - 1; onClicked: root.at++
                Symbol { anchors.centerIn: parent; text: "chevron_right"; size: 22; color: root.at < root.history.length - 1 ? Theme.text : Theme.textTertiary } }
            Text { anchors.verticalCenter: parent.verticalCenter; text: root.paneInfo.title; color: Theme.text
                font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Bold }
        }
        Rectangle { y: 50; width: parent.width; height: 1; color: Theme.hairline }
        Flickable {
            id: page
            anchors { fill: parent; topMargin: 51 }
            contentHeight: loader.height + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Loader {
                id: loader
                x: 24; y: 20
                width: page.width - 48
                source: "panes/" + root.pane.charAt(0).toUpperCase() + root.pane.slice(1) + ".qml"
                onSourceChanged: page.contentY = 0
            }
        }
    }
}
