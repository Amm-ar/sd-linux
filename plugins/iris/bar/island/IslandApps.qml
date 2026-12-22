pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.iris.style
import qs.modules.iris.components
import qs.modules.iris.pieces
import qs.modules.iris.state
import qs.modules.iris.dock

// The Dock in the bar: Applications, then pinned apps, then the others open. A dot under an open app, longer under the
// one in use. A click opens, brings back or sets aside; an app with several windows lists them. Right-click: its menu.
// Dragged, an icon moves along the row.
Flickable {
    id: apps

    property string kind: ""
    property bool light: false
    property var backdrop: null
    property bool vertical: false
    property real size: 32
    property real face: 32
    property real limit: 400
    property string screenName: ""

    readonly property real d: IrisStyle.density
    readonly property bool launcher: Config.options?.iris?.dock?.launcher ?? true
    readonly property var list: {
        const base = IrisDockOrder.entries
        if (!apps.slideIds) return base
        const byId = {}
        for (const e of base) byId[e.appId] = e
        const out = apps.slideIds.filter(id => id === "SEPARATOR" || byId[id] !== undefined)
            .map(id => id === "SEPARATOR" ? ({ appId: "SEPARATOR" }) : byId[id])
        for (const e of base) if (e.appId !== "SEPARATOR" && !apps.slideIds.includes(e.appId)) out.push(e)
        return out
    }
    readonly property real gapSize: Math.round(9 * apps.d)

    // Dragged along the row, an icon takes the place nearest the pointer; let go, the order is kept as the Dock kept it.
    readonly property bool reorder: Config.options?.iris?.dock?.reorder ?? true
    property string slideApp: ""
    property var slideIds: null
    property real slideAt: 0
    function centreIn(ids: var, appId: string): real {
        let at = apps.launcher ? apps.size : 0
        for (const id of ids) {
            const w = id === "SEPARATOR" ? apps.gapSize : apps.size
            if (id === appId) return at + w / 2
            at += w
        }
        return at
    }
    function slideBegin(appId: string): void {
        apps.slideIds = IrisDockOrder.entries.map(e => e.appId)
        apps.slideApp = appId
    }
    function slideTo(along: real): void {
        if (!apps.slideApp) return
        apps.slideAt = along
        const others = apps.slideIds.filter(id => id !== apps.slideApp)
        let best = apps.slideIds
        let bestDistance = Math.abs(apps.centreIn(best, apps.slideApp) - along)
        for (let k = 0; k <= others.length; k++) {
            const ids = others.slice(0, k).concat([apps.slideApp], others.slice(k))
            // A separator never ends up first or last.
            if (ids[0] === "SEPARATOR" || ids[ids.length - 1] === "SEPARATOR") continue
            const distance = Math.abs(apps.centreIn(ids, apps.slideApp) - along)
            if (distance < bestDistance - 0.5) { best = ids; bestDistance = distance }
        }
        if (best !== apps.slideIds) apps.slideIds = best
    }
    function slideEnd(): void {
        if (!apps.slideApp) return
        IrisDockOrder.drop(apps.slideApp, apps.slideIds)
        apps.slideApp = ""
        apps.slideIds = null
    }
    readonly property int focusedId: NiriService.activeWindow?.id ?? -1
    readonly property color ink: apps.light ? IrisStyle.inkOnLight : IrisStyle.text

    implicitWidth: apps.vertical ? apps.size : Math.min(apps.limit, row.implicitWidth)
    implicitHeight: apps.vertical ? Math.min(apps.limit, row.implicitHeight) : apps.size
    contentWidth: row.implicitWidth
    contentHeight: row.implicitHeight
    flickableDirection: apps.vertical ? Flickable.VerticalFlick : Flickable.HorizontalFlick
    boundsBehavior: Flickable.StopAtBounds
    interactive: false // the wheel scrolls it; a drag moves an icon
    clip: true

    readonly property string sortingConsumer: "irisBarApps:" + apps.screenName
    Component.onCompleted: CompositorService.setSortingConsumer(apps.sortingConsumer, true)
    Component.onDestruction: CompositorService.setSortingConsumer(apps.sortingConsumer, false)

    // The wheel walks along a row longer than its room.
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        enabled: row.implicitWidth > apps.width + 1 || row.implicitHeight > apps.height + 1
        onWheel: event => {
            const by = event.angleDelta.y !== 0 ? -event.angleDelta.y / 2 : -event.pixelDelta.y
            if (apps.vertical) apps.contentY = Math.max(0, Math.min(apps.contentHeight - apps.height, apps.contentY + by))
            else apps.contentX = Math.max(0, Math.min(apps.contentWidth - apps.width, apps.contentX + by))
        }
    }

    function windowsOf(app): var { return Array.from(app?.toplevels ?? []) }
    function nameOf(appId: string): string {
        return IrisPieces.appName(AppSearch.lookupDesktopEntry(appId)) || appId
    }
    function launch(appId: string): void {
        const entry = AppSearch.lookupDesktopEntry(appId)
        if (entry) AppSearch.launchEntry(entry)
    }
    function focusWindow(window): void {
        const id = window?.niriWindowId
        if (CompositorService.isNiri && id !== undefined) {
            if (MinimizedWindows.isMinimized(id)) MinimizedWindows.restore(id)
            else if (!IrisDockOrder.minimizeCurrent(window)) NiriService.focusWindow(id)
        } else window?.activate()
    }
    function windowRows(app): var {
        return apps.windowsOf(app).map(window => ({
            text: String(window.title ?? "") || apps.nameOf(app.appId),
            iconName: MinimizedWindows.isMinimized(window.niriWindowId ?? -1) ? "minimize"
                : window.niriWindowId === apps.focusedId ? "radio_button_checked" : "select_window",
            action: () => apps.focusWindow(window)
        }))
    }
    function menuFor(app): var {
        const windows = apps.windowsOf(app)
        const rows = [{ type: "header", text: apps.nameOf(app.appId), image: IrisPieces.appIcon(app.appId) }]
        if (windows.length > 0) rows.push(...apps.windowRows(app), { type: "separator" })
        rows.push({ text: Translation.tr("New window"), iconName: "open_in_new", action: () => apps.launch(app.appId) })
        rows.push({ text: app.pinned ? Translation.tr("Unpin") : Translation.tr("Pin"), iconName: app.pinned ? "keep_off" : "keep",
            action: () => TaskbarApps.togglePin(app.appId) })
        if (windows.some(window => IrisDockOrder.canClose(window)))
            rows.push({ text: windows.length > 1 ? Translation.tr("Close all windows") : Translation.tr("Close window"),
                iconName: "close", danger: true, action: () => windows.forEach(window => IrisDockOrder.closeWindow(window)) })
        return rows
    }

    Grid {
        id: row
        columns: apps.vertical ? 1 : 200
        flow: apps.vertical ? Grid.TopToBottom : Grid.LeftToRight
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: Grid.AlignHCenter
        move: Transition {
            enabled: IrisStyle.motionEnabled
            NumberAnimation { properties: "x,y"; duration: IrisStyle.duration(180); easing.type: IrisStyle.feedbackEasing }
        }

        MouseArea {
            id: launcherButton
            visible: apps.launcher
            width: apps.size
            height: apps.size
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: Translation.tr("Applications")
            onClicked: {
                // Under labwc's Mac look the apps open as Launchpad.
                if (IrisState.launchpadWanted && (Config.options?.iris?.dock?.launcherOpens ?? "apps") === "apps") {
                    IrisState.launchpadOpen = !IrisState.launchpadOpen
                    return
                }
                if (!GlobalStates.searchOpen && (Config.options?.iris?.dock?.launcherOpens ?? "apps") === "apps")
                    IrisState.spotlightQuery = Config.options?.search?.prefix?.app ?? ">"
                if (!GlobalStates.searchOpen) {
                    const at = launcherButton.mapToItem(null, 0, 0)
                    IrisState.spotlightFromDock = false
                    IrisState.spotlightFromBar = { screen: apps.screenName, x: at.x, y: at.y + launcherButton.height }
                }
                GlobalStates.searchOpen = !GlobalStates.searchOpen
            }
            Rectangle {
                anchors.centerIn: parent
                width: apps.face
                height: width
                radius: IrisStyle.capsule(height)
                color: apps.ink
                opacity: launcherButton.pressed ? 0.24 : launcherButton.containsMouse || GlobalStates.searchOpen ? 0.12 : 0
                Behavior on opacity { NumberAnimation { duration: IrisStyle.duration(120); easing.type: IrisStyle.feedbackEasing } }
            }
            MaterialSymbol {
                anchors.centerIn: parent
                text: "apps"
                iconSize: Math.round(apps.face * 0.62)
                color: apps.ink
            }
        }

        Repeater {
            model: ScriptModel { values: apps.list; objectProp: "appId" }
            delegate: Item {
                id: slot
                required property var modelData
                readonly property bool gap: slot.modelData.appId === "SEPARATOR"
                width: slot.gap ? (apps.vertical ? apps.size : apps.gapSize) : apps.size
                height: slot.gap ? (apps.vertical ? apps.gapSize : apps.size) : apps.size
                readonly property bool held: apps.slideApp === slot.modelData.appId
                z: slot.held ? 2 : 0
                // Held, it stays under the pointer while the others make way.
                transform: Translate {
                    x: slot.held && !apps.vertical ? apps.slideAt - slot.x - slot.width / 2 : 0
                    y: slot.held && apps.vertical ? apps.slideAt - slot.y - slot.height / 2 : 0
                }

                Rectangle {
                    visible: slot.gap
                    anchors.centerIn: parent
                    width: apps.vertical ? Math.round(apps.face * 0.6) : 1
                    height: apps.vertical ? 1 : Math.round(apps.face * 0.6)
                    color: apps.ink
                    opacity: 0.22
                }

                MouseArea {
                    id: button
                    visible: !slot.gap
                    anchors.fill: parent
                    readonly property var windows: apps.windowsOf(slot.modelData)
                    readonly property bool open: button.windows.length > 0
                    readonly property bool current: button.windows.some(window => window.niriWindowId === apps.focusedId)
                    readonly property bool hidden: button.open && button.windows.every(window => MinimizedWindows.isMinimized(window.niriWindowId ?? -1))
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    hoverEnabled: true
                    preventStealing: true
                    property real pressAlong: NaN
                    property bool dragged: false
                    function along(mouse): real {
                        const p = button.mapToItem(row, mouse.x, mouse.y)
                        return apps.vertical ? p.y : p.x
                    }
                    onPressed: mouse => {
                        button.dragged = false
                        button.pressAlong = mouse.button === Qt.LeftButton && apps.reorder ? button.along(mouse) : NaN
                    }
                    onPositionChanged: mouse => {
                        if (!Number.isFinite(button.pressAlong) || !button.pressed) return
                        const at = button.along(mouse)
                        if (!button.dragged && Math.abs(at - button.pressAlong) < 6 * apps.d) return
                        if (!button.dragged) { button.dragged = true; apps.slideBegin(slot.modelData.appId) }
                        apps.slideTo(at)
                    }
                    onReleased: if (button.dragged) apps.slideEnd()
                    onCanceled: if (button.dragged) { apps.slideApp = ""; apps.slideIds = null; button.dragged = false }
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: apps.nameOf(slot.modelData.appId)
                    onClicked: mouse => {
                        if (button.dragged) return
                        if (mouse.button === Qt.RightButton) {
                            menu.model = apps.menuFor(slot.modelData)
                            menu.requestOpen()
                        } else if (mouse.button === Qt.MiddleButton) {
                            apps.launch(slot.modelData.appId)
                            bounce.restart()
                        } else if (button.windows.length > 1) {
                            menu.model = apps.windowRows(slot.modelData)
                            menu.requestOpen()
                        } else if (IrisDockOrder.activate(slot.modelData)) {
                            bounce.restart()
                        }
                        if (NiriService.inOverview && mouse.button === Qt.LeftButton && button.windows.length <= 1) NiriService.toggleOverview()
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: apps.face
                        height: width
                        radius: IrisStyle.capsule(height)
                        color: apps.ink
                        opacity: button.pressed ? 0.24 : button.containsMouse ? 0.14 : button.current ? 0.1 : 0
                        Behavior on opacity { NumberAnimation { duration: IrisStyle.duration(120); easing.type: IrisStyle.feedbackEasing } }
                    }
                    SmartAppIcon {
                        id: icon
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: apps.vertical ? 0 : -Math.round(1 * apps.d)
                        icon: IrisPieces.appIcon(slot.modelData.appId)
                        fallback: "application-x-executable"
                        iconSize: Math.round(apps.face * 0.7)
                        width: iconSize
                        height: iconSize
                        opacity: button.hidden ? 0.6 : 1
                        scale: button.pressed ? IrisStyle.pressScale(0.9) : 1
                        Behavior on scale { NumberAnimation { duration: IrisStyle.duration(120); easing.type: IrisStyle.feedbackEasing } }
                        SequentialAnimation on anchors.verticalCenterOffset {
                            id: bounce
                            running: false
                            NumberAnimation { to: -Math.round(4 * apps.d); duration: IrisStyle.duration(140); easing.type: Easing.OutCubic }
                            NumberAnimation { to: apps.vertical ? 0 : -Math.round(1 * apps.d); duration: IrisStyle.duration(220); easing.type: Easing.OutBounce }
                        }
                    }
                    // Open: a dot under it; the one in use, a short line.
                    Rectangle {
                        visible: button.open
                        x: apps.vertical ? Math.round(1 * apps.d) : Math.round((parent.width - width) / 2)
                        y: apps.vertical ? Math.round((parent.height - height) / 2) : parent.height - height - Math.round(2 * apps.d)
                        readonly property real along: button.current ? Math.round(10 * apps.d) : Math.round(3 * apps.d)
                        width: apps.vertical ? Math.round(3 * apps.d) : along
                        height: apps.vertical ? along : Math.round(3 * apps.d)
                        radius: Math.min(width, height) / 2
                        color: button.current ? IrisStyle.accent : apps.ink
                        opacity: button.current ? 1 : button.hidden ? 0.35 : 0.6
                        Behavior on width { NumberAnimation { duration: IrisStyle.duration(160); easing.type: IrisStyle.feedbackEasing } }
                        Behavior on height { NumberAnimation { duration: IrisStyle.duration(160); easing.type: IrisStyle.feedbackEasing } }
                    }
                    StyledToolTip {
                        text: apps.nameOf(slot.modelData.appId)
                        extraVisibleCondition: button.containsMouse && !menu.active && !apps.slideApp
                    }
                    IrisDesktopMenu {
                        id: menu
                        anchorItem: button
                        opensToward: apps.vertical ? "right" : "down"
                    }
                }
            }
        }
    }
}
