pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.iris.style
import qs.modules.iris.state
import qs.modules.iris.pieces
import qs.modules.iris.frame

// Every app on pages, as a Mac's Launchpad: the wallpaper blurred behind, a search field on top, a grid of 7 by 5 a
// page, pages turned by the wheel, a swipe or the arrows, dots for where you are. A click opens an app; Esc, a click
// on nothing, or the key again puts it away.
PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === (GlobalStates.focusedScreen?.name ?? "")) ?? Quickshell.screens[0]
    color: "transparent"
    // Over the menu bar too, but never the Dock, as a Mac's. The window spans the screen and paints and listens only
    // above a bottom Dock, which stays in sight and takes its own clicks (a layer that went away under a still pointer
    // handed labwc no pointer back, so the Dock's button could not open it again). Carrying an app, it listens over the
    // Dock too: the let-go lands here, and the app goes on the Dock. A Dock on a side keeps its strip outside.
    exclusionMode: ExclusionMode.Ignore
    readonly property real dockReserve: IrisFrame.dockEdge === "bottom" ? Math.round(IrisFrame.band + IrisFrame.dockVisualDepth) : 0
    mask: Region { item: listening }
    margins.left: IrisFrame.dockEdge === "left" ? Math.round(IrisFrame.band + IrisFrame.dockVisualDepth) : 0
    margins.right: IrisFrame.dockEdge === "right" ? Math.round(IrisFrame.band + IrisFrame.dockVisualDepth) : 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:iris-launchpad"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors { top: true; bottom: true; left: true; right: true }
    visible: shown || fade.running

    readonly property real d: IrisStyle.density
    readonly property bool shown: IrisState.launchpadOpen
    readonly property int columns: 7
    readonly property int rows: 5
    readonly property int perPage: root.columns * root.rows
    readonly property var all: Array.from(AppSearch.list ?? []).filter(entry => !entry.noDisplay)
    property string query: ""
    readonly property var found: {
        const text = root.query.trim()
        if (text.length === 0) return root.all
        return Array.from(AppSearch.fuzzyQuery(text) ?? []).map(result => result?.entry ?? result).filter(entry => !!entry)
    }
    readonly property int pages: Math.max(1, Math.ceil(root.found.length / root.perPage))

    function close(): void { IrisState.launchpadOpen = false }
    function launch(entry): void {
        if (!entry) return
        AppSearch.launchEntry(entry)
        root.close()
    }
    // An app carried out of the grid: put on the Dock where it is let go below this window.
    property var carried: null
    property real carriedSize: 64
    property point carriedAt: Qt.point(0, 0)
    function pin(entry): void {
        const id = String(entry?.id ?? "")
        if (id.length === 0) return
        const pinned = Array.from(Config.options?.apps?.pinned ?? []).map(p => String(p).toLowerCase())
        if (!pinned.includes(id.toLowerCase())) TaskbarApps.togglePin(id)
    }
    // Over the Dock the carried app is offered to it (IrisDock.takeIncoming), which makes room and pins it where let go.
    function offer(entry, done: bool): void {
        const over = root.carriedAt.y >= stage.height
        if (!over) { if (IrisState.dockIncoming) IrisState.dockIncoming = null; return }
        IrisState.dockIncoming = { appId: String(entry?.id ?? ""), screen: root.screen?.name ?? "", x: root.carriedAt.x, done: done }
        if (!done) return
        Qt.callLater(() => { IrisState.dockIncoming = null })
        settleCheck.entry = entry
        settleCheck.restart()
    }
    // A Dock that did not take it (on another screen, or a side Dock) still keeps it: at the end.
    Timer { id: settleCheck; property var entry: null; interval: 300; onTriggered: root.pin(entry) }
    function turn(by: int): void {
        pager.currentIndex = Math.max(0, Math.min(root.pages - 1, pager.currentIndex + by))
    }

    onShownChanged: {
        if (root.shown) {
            root.query = ""
            search.text = ""
            pager.currentIndex = 0
            Qt.callLater(() => search.forceActiveFocus())
        }
    }
    onQueryChanged: pager.currentIndex = 0

    Item {
        id: listening
        width: root.width
        height: root.carried !== null ? root.height : root.height - root.dockReserve
    }

    Item {
        id: stage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.height - root.dockReserve
        clip: true
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: IrisStyle.duration(200); easing.type: Easing.OutCubic } }

        // The wallpaper, blurred and dimmed: what a Mac's Launchpad lays over the desktop.
        Image {
            id: wallpaper
            width: root.width
            height: root.height
            source: Config.options?.background?.wallpaperPath ? "file://" + Config.options.background.wallpaperPath : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.round(root.width / 4), Math.round(root.height / 4))
            asynchronous: true
            visible: false
        }
        MultiEffect {
            width: root.width
            height: root.height
            source: wallpaper
            blurEnabled: true
            blur: 1
            blurMax: 48
            saturation: 0.15
            brightness: IrisStyle.light ? 0.05 : -0.1
        }
        Rectangle { anchors.fill: parent; color: IrisStyle.light ? "#33ffffff" : "#59000000" }
        MouseArea { anchors.fill: parent; onClicked: root.close() }

        // The search field, as a Mac's, small and centred over the grid
        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(44 * root.d)
            width: Math.round(240 * root.d)
            height: Math.round(30 * root.d)
            radius: Math.round(8 * root.d)
            color: IrisStyle.light ? "#59ffffff" : "#40ffffff"
            border.width: 1
            border.color: IrisStyle.light ? "#33000000" : "#33ffffff"
            Row {
                anchors.centerIn: search.text.length > 0 || search.activeFocus ? undefined : parent
                anchors.left: search.text.length > 0 || search.activeFocus ? parent.left : undefined
                anchors.leftMargin: Math.round(9 * root.d)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(5 * root.d)
                MaterialSymbol {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "search"
                    iconSize: Math.round(16 * root.d)
                    color: IrisStyle.light ? "#99000000" : "#b3ffffff"
                }
                Text {
                    visible: search.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: Translation.tr("Search")
                    color: IrisStyle.light ? "#99000000" : "#b3ffffff"
                    font.family: IrisStyle.fontMain
                    font.pixelSize: IrisStyle.typeBody
                }
            }
            TextInput {
                id: search
                anchors.fill: parent
                anchors.leftMargin: Math.round(30 * root.d)
                anchors.rightMargin: Math.round(10 * root.d)
                verticalAlignment: TextInput.AlignVCenter
                color: IrisStyle.light ? "#e6000000" : "#ffffff"
                font.family: IrisStyle.fontMain
                font.pixelSize: IrisStyle.typeBody
                selectByMouse: true
                onTextChanged: root.query = text
                Keys.onEscapePressed: event => { if (text.length > 0) text = ""; else root.close() }
                Keys.onReturnPressed: root.launch(root.found[pager.currentIndex * root.perPage])
                Keys.onEnterPressed: root.launch(root.found[pager.currentIndex * root.perPage])
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_PageDown || (event.key === Qt.Key_Right && text.length === 0)) { root.turn(1); event.accepted = true }
                    else if (event.key === Qt.Key_PageUp || (event.key === Qt.Key_Left && text.length === 0)) { root.turn(-1); event.accepted = true }
                }
            }
        }

        // The pages of icons
        ListView {
            id: pager
            anchors.top: field.bottom
            anchors.topMargin: Math.round(36 * root.d)
            anchors.bottom: dots.top
            anchors.bottomMargin: Math.round(20 * root.d)
            anchors.left: parent.left
            anchors.right: parent.right
            orientation: ListView.Horizontal
            snapMode: ListView.SnapOneItem
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: IrisStyle.duration(320)
            boundsBehavior: Flickable.StopAtBounds
            clip: false
            model: root.pages
            delegate: Item {
                id: page
                required property int index
                width: pager.width
                height: pager.height
                readonly property var apps: root.found.slice(page.index * root.perPage, (page.index + 1) * root.perPage)
                readonly property real side: Math.min(width * 0.8, height * 1.75)
                Grid {
                    id: grid
                    anchors.centerIn: parent
                    columns: root.columns
                    readonly property real cellW: Math.floor(page.side / root.columns)
                    readonly property real cellH: Math.floor(page.height / root.rows)
                    Repeater {
                        model: page.apps
                        delegate: MouseArea {
                            id: cell
                            required property var modelData
                            width: grid.cellW
                            height: grid.cellH
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            preventStealing: true
                            // Dragged, its copy follows the pointer; let go over the Dock (below this window) it is pinned.
                            property point pressAt: Qt.point(0, 0)
                            property bool dragged: false
                            onPressed: mouse => { cell.pressAt = Qt.point(mouse.x, mouse.y); cell.dragged = false }
                            onPositionChanged: mouse => {
                                if (!cell.pressed) return
                                if (!cell.dragged && Math.hypot(mouse.x - cell.pressAt.x, mouse.y - cell.pressAt.y) < 8 * root.d) return
                                if (!cell.dragged) { cell.dragged = true; root.carried = cell.modelData; root.carriedSize = cell.iconSize }
                                root.carriedAt = cell.mapToItem(stage, mouse.x, mouse.y)
                                root.offer(cell.modelData, false)
                            }
                            onReleased: mouse => {
                                if (!cell.dragged) return
                                root.carriedAt = cell.mapToItem(stage, mouse.x, mouse.y)
                                root.offer(cell.modelData, true)
                                root.carried = null
                            }
                            onCanceled: { cell.dragged = false; root.carried = null; IrisState.dockIncoming = null }
                            onClicked: if (!cell.dragged) root.launch(cell.modelData)
                            Accessible.role: Accessible.Button
                            Accessible.name: String(cell.modelData?.name ?? "")
                            readonly property real iconSize: Math.round(Math.min(grid.cellW * 0.55, grid.cellH * 0.6, 88 * root.d))
                            SmartAppIcon {
                                id: appIcon
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Math.round((cell.height - cell.iconSize - label.height - 8 * root.d) / 2)
                                icon: String(cell.modelData?.icon ?? "")
                                fallback: "application-x-executable"
                                iconSize: cell.iconSize
                                scale: cell.pressed ? 0.9 : 1
                                opacity: root.carried === cell.modelData ? 0.25 : cell.pressed ? 0.7 : 1
                                Behavior on scale { NumberAnimation { duration: IrisStyle.duration(90) } }
                            }
                            Text {
                                id: label
                                anchors.top: appIcon.bottom
                                anchors.topMargin: Math.round(8 * root.d)
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: grid.cellW - Math.round(12 * root.d)
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: String(cell.modelData?.name ?? "")
                                color: "#ffffff"
                                style: Text.Raised
                                styleColor: "#40000000"
                                font.family: IrisStyle.fontMain
                                font.pixelSize: IrisStyle.typeMeta
                            }
                        }
                    }
                }
            }
            // Pages turn by the wheel or a two-finger swipe, one at a time.
            WheelHandler {
                property real gathered: 0
                property real lastTurn: 0
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? -event.angleDelta.x : -event.angleDelta.y
                    gathered += delta
                    const now = Date.now()
                    if (Math.abs(gathered) >= 120 && now - lastTurn > 350) {
                        root.turn(gathered > 0 ? 1 : -1)
                        lastTurn = now
                        gathered = 0
                    }
                }
            }
        }

        Text {
            anchors.centerIn: pager
            visible: root.found.length === 0
            text: Translation.tr("No Results")
            color: "#ccffffff"
            font.family: IrisStyle.fontMain
            font.pixelSize: IrisStyle.typeTitle
        }

        // Where you are among the pages
        Row {
            id: dots
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(20 * root.d)
            spacing: 0
            visible: root.pages > 1
            Repeater {
                model: root.pages
                // A dot of 8, a target of 24: easy to hit.
                delegate: MouseArea {
                    required property int index
                    width: Math.round(24 * root.d)
                    height: width
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pager.currentIndex = index
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(8 * root.d)
                        height: width
                        radius: width / 2
                        color: "#ffffff"
                        opacity: pager.currentIndex === parent.index ? 0.95 : 0.35
                    }
                }
            }
        }
    }

    // The app being carried, under the pointer; over the Dock, the Dock makes room for it.
    Item {
        visible: root.carried !== null && !overDock
        z: 50
        x: Math.round(root.carriedAt.x - width / 2)
        y: Math.round(root.carriedAt.y - height / 2)
        width: root.carriedSize
        height: root.carriedSize
        readonly property bool overDock: root.carriedAt.y >= stage.height
        SmartAppIcon {
            anchors.fill: parent
            icon: String(root.carried?.icon ?? "")
            fallback: "application-x-executable"
            iconSize: root.carriedSize
        }
    }
}
