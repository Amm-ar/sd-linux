import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.core

// Every app on pages, as a Mac's Launchpad: the wallpaper blurred behind, a search field, 7 by 5 a page, dots under them.
// The Dock stays in sight and takes its own clicks; an app dragged onto it is kept there, where it is let go.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: (Shell.launchpadOpen || fade.running) && screen === Quickshell.screens[0] // one screen only: two would fight over the keyboard
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:launchpad"
    WlrLayershell.keyboardFocus: Shell.launchpadOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    // Above the Dock it paints and listens; carrying an app, over the Dock too, so the let-go lands here.
    readonly property int dockHeight: Settings.data.dockIconSize + 12 + Settings.data.dockGap
    mask: Region { item: listening }
    Item { id: listening; width: root.width; height: root.carried ? root.height : root.height - root.dockHeight }

    readonly property int columns: 7
    readonly property int rows: 5
    readonly property var all: Array.from(DesktopEntries.applications.values ?? []).filter(e => !e.noDisplay)
        .sort((a, b) => String(a.name).localeCompare(String(b.name)))
    property string query: ""
    readonly property var found: {
        const q = root.query.trim().toLowerCase()
        if (!q) return root.all
        const hits = root.all.filter(e => [e.name, e.genericName, e.id].concat(Array.from(e.keywords ?? []))
            .some(t => String(t ?? "").toLowerCase().includes(q)))
        return hits.sort((a, b) => Number(!String(a.name).toLowerCase().startsWith(q)) - Number(!String(b.name).toLowerCase().startsWith(q)))
    }
    readonly property int pages: Math.max(1, Math.ceil(root.found.length / (root.columns * root.rows)))
    property var carried: null
    property point carriedAt: Qt.point(0, 0)

    function close(): void { Shell.launchpadOpen = false }
    function launch(entry): void { if (entry) { Apps.run(entry); root.close() } }
    function turn(by: int): void { pager.currentIndex = Math.max(0, Math.min(root.pages - 1, pager.currentIndex + by)) }
    function offer(entry, done: bool): void {
        if (root.carriedAt.y < stage.height) { Shell.dockIncoming = null; return }
        Shell.dockIncoming = { appId: String(entry.id), screen: root.screen.name, x: root.carriedAt.x, done: done }
        if (done) Qt.callLater(() => Shell.dockIncoming = null)
    }
    Connections {
        target: Shell
        function onLaunchpadOpenChanged(): void {
            if (!Shell.launchpadOpen) return
            search.text = ""
            pager.currentIndex = 0
            Qt.callLater(() => search.forceActiveFocus())
        }
    }

    Item {
        id: stage
        width: root.width
        height: root.height - root.dockHeight
        clip: true
        opacity: Shell.launchpadOpen ? 1 : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: 180; easing.type: Easing.OutCubic } }
        // The icons settle in from a little larger, as the Mac's Launchpad opens.
        scale: Shell.launchpadOpen ? 1 : 1.06
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Image {
            id: wallpaper
            width: root.width; height: root.height
            source: Settings.data.wallpaper ? "file://" + Settings.data.wallpaper : ""
            sourceSize: Qt.size(root.width / 4, root.height / 4)
            fillMode: Image.PreserveAspectCrop
            visible: false
        }
        MultiEffect {
            width: root.width; height: root.height
            source: wallpaper
            blurEnabled: true; blur: 1; blurMax: 48; saturation: 0.15
            brightness: Theme.dark ? -0.1 : 0.05
        }
        Rectangle { anchors.fill: parent; color: Theme.dark ? "#59000000" : "#33ffffff" }
        MouseArea { anchors.fill: parent; onClicked: root.close() }

        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            y: 44
            width: 240; height: 30; radius: 8
            color: Theme.dark ? "#40ffffff" : "#59ffffff"
            border.width: 1
            border.color: Theme.dark ? "#33ffffff" : "#33000000"
            Row {
                x: search.text.length > 0 || search.activeFocus ? 9 : (parent.width - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Symbol { anchors.verticalCenter: parent.verticalCenter; text: "search"; size: 16; color: Theme.dark ? "#b3ffffff" : "#99000000" }
                Text {
                    visible: search.text.length === 0
                    text: "Search"
                    color: Theme.dark ? "#b3ffffff" : "#99000000"
                    font.family: Theme.font; font.pixelSize: Theme.textSize
                }
            }
            TextInput {
                id: search
                anchors.fill: parent; anchors.leftMargin: 30; anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.dark ? "#ffffff" : "#e6000000"
                font.family: Theme.font; font.pixelSize: Theme.textSize
                onTextChanged: { root.query = text; pager.currentIndex = 0 }
                Keys.onEscapePressed: { if (text.length > 0) text = ""; else root.close() }
                Keys.onReturnPressed: root.launch(root.found[pager.currentIndex * root.columns * root.rows])
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Right && text.length === 0 || event.key === Qt.Key_PageDown) { root.turn(1); event.accepted = true }
                    else if (event.key === Qt.Key_Left && text.length === 0 || event.key === Qt.Key_PageUp) { root.turn(-1); event.accepted = true }
                }
            }
        }

        ListView {
            id: pager
            anchors { top: field.bottom; topMargin: 36; bottom: dots.top; bottomMargin: 20; left: parent.left; right: parent.right }
            orientation: ListView.Horizontal
            snapMode: ListView.SnapOneItem
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: 320
            boundsBehavior: Flickable.StopAtBounds
            model: root.pages
            delegate: Item {
                id: page
                required property int index
                width: pager.width; height: pager.height
                readonly property int per: root.columns * root.rows
                Grid {
                    id: grid
                    anchors.centerIn: parent
                    columns: root.columns
                    readonly property real cellW: Math.floor(Math.min(page.width * 0.8, page.height * 1.75) / root.columns)
                    readonly property real cellH: Math.floor(page.height / root.rows)
                    Repeater {
                        model: root.found.slice(page.index * page.per, (page.index + 1) * page.per)
                        delegate: MouseArea {
                            id: cell
                            required property var modelData
                            width: grid.cellW; height: grid.cellH
                            preventStealing: true
                            property point pressAt
                            property bool dragged: false
                            readonly property real iconSize: Math.round(Math.min(grid.cellW * 0.55, grid.cellH * 0.6, 88))
                            onPressed: mouse => { pressAt = Qt.point(mouse.x, mouse.y); dragged = false }
                            onPositionChanged: mouse => {
                                if (!pressed || !dragged && Math.hypot(mouse.x - pressAt.x, mouse.y - pressAt.y) < 8) return
                                if (!dragged) { dragged = true; root.carried = cell.modelData }
                                root.carriedAt = cell.mapToItem(stage, mouse.x, mouse.y)
                                root.offer(cell.modelData, false)
                            }
                            onReleased: mouse => {
                                if (!dragged) return
                                root.carriedAt = cell.mapToItem(stage, mouse.x, mouse.y)
                                root.offer(cell.modelData, true)
                                root.carried = null
                            }
                            onCanceled: { dragged = false; root.carried = null; Shell.dockIncoming = null }
                            onClicked: if (!dragged) root.launch(cell.modelData)
                            Image {
                                id: icon
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Math.round((cell.height - cell.iconSize - 24) / 2)
                                width: cell.iconSize; height: cell.iconSize
                                source: Quickshell.iconPath(cell.modelData.icon, "application-x-executable")
                                sourceSize: Qt.size(cell.iconSize * 2, cell.iconSize * 2)
                                opacity: root.carried === cell.modelData ? 0.25 : cell.pressed ? 0.7 : 1
                                scale: cell.pressed ? 0.9 : 1
                                Behavior on scale { NumberAnimation { duration: 90 } }
                            }
                            Text {
                                anchors { top: icon.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
                                width: grid.cellW - 12
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: cell.modelData.name
                                color: "#ffffff"; style: Text.Raised; styleColor: "#40000000"
                                font.family: Theme.font; font.pixelSize: 12
                            }
                        }
                    }
                }
            }
            WheelHandler {
                property real gathered: 0
                property real last: 0
                onWheel: event => {
                    gathered += Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? -event.angleDelta.x : -event.angleDelta.y
                    if (Math.abs(gathered) >= 120 && Date.now() - last > 350) { root.turn(gathered > 0 ? 1 : -1); last = Date.now(); gathered = 0 }
                }
            }
        }
        Text {
            anchors.centerIn: pager
            visible: root.found.length === 0
            text: "No Results"
            color: "#ccffffff"; font.family: Theme.font; font.pixelSize: 18
        }
        Row {
            id: dots
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
            visible: root.pages > 1
            Repeater {
                model: root.pages
                delegate: MouseArea {
                    required property int index
                    width: 24; height: 24
                    onClicked: pager.currentIndex = index
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "#ffffff"; opacity: pager.currentIndex === parent.index ? 0.95 : 0.35 }
                }
            }
        }
    }
    Image {
        visible: root.carried !== null && root.carriedAt.y < stage.height
        x: root.carriedAt.x - width / 2; y: root.carriedAt.y - height / 2
        width: 72; height: 72
        source: root.carried ? Quickshell.iconPath(root.carried.icon, "application-x-executable") : ""
        sourceSize: Qt.size(144, 144)
    }
}
