pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common
import qs.services

// iRiS's own shell state: what its surfaces publish to each other and what its IPC asks of them. It travels with
// iRiS; the base never reads it.
Singleton {
    id: root

    readonly property bool worn: Plugins.active === "iris"

    property string sessionActionRequest: ""
    // Launchpad (launchpad/IrisLaunchpad.qml): every app on pages, under labwc's Mac look.
    property bool launchpadOpen: false
    // An app carried from Launchpad over the Dock: { appId, screen, x (on the screen), done }; null when it leaves.
    property var dockIncoming: null
    readonly property bool launchpadWanted: CompositorService.isLabwc

    /// Launchpad: every app on pages, with search, as on a Mac (the labwc session's Dock opens it).
    ///
    /// ```xml
    /// <keybind key="W-a"><action name="Execute" command="inir launchpad toggle" /></keybind>
    /// ```
    IpcHandler {
        target: "launchpad"
        /// Open or close it
        function toggle(): void { root.launchpadOpen = !root.launchpadOpen }
        /// Open it
        function open(): void { root.launchpadOpen = true }
        /// Close it
        function close(): void { root.launchpadOpen = false }
    }
    onWornChanged: if (!worn) sessionActionRequest = ""

    // ── A look per session ──
    // labwc is the Mac-style desktop: a menu bar and a Dock at the bottom; Niri and the others keep their own. These
    // keys are set aside for the session left and brought back for the one entered. labwc starts from macLook.
    readonly property var sessionLookKeys: ["iris.bar.layout", "iris.bar.strip", "iris.bar.notch", "iris.bar.height",
        "iris.bar.composition", "iris.bar.fullStart", "iris.bar.fullCenter", "iris.bar.fullEnd", "iris.bar.windowShows",
        "iris.bar.clockStyle", "iris.dock.enable", "iris.dock.position", "iris.dock.autoHide", "iris.dock.magnification",
        "iris.dock.material", "iris.dock.notch", "iris.dock.iconSize", "iris.dock.reserveSpace",
        "performance.lowPower", "background.effects.enableBlur", "iris.appearance.glass.mode", "iris.appearance.glass.tint",
        "background.widgets.clock.enable", "iris.bar.batteryInline", "iris.dock.gap",
        "iris.notifications.position", "iris.appearance.places.notifications", "iris.appearance.morph",
        "iris.appearance.theme.openTime", "iris.desktopMenu.wallpaper", "iris.appearance.design", "iris.desktopMenu.items",
        "iris.sidebars.left.enable", "iris.sidebars.right.enable"]
    readonly property var macLook: ({
        "iris.bar.layout": "menubar", "iris.bar.strip": "band", "iris.bar.notch": false, "iris.bar.height": 32,
        "iris.bar.composition": "unified", "iris.bar.fullStart": ["system", "window"], "iris.bar.fullCenter": ["island"],
        "iris.bar.fullEnd": ["tray", "battery", "network", "controls", "time"], "iris.bar.windowShows": "app",
        "iris.bar.clockStyle": "dateTime", "iris.dock.enable": true, "iris.dock.position": "bottom", "iris.dock.autoHide": false,
        "iris.dock.magnification": true, "iris.dock.material": "glass", "iris.dock.notch": false, "iris.dock.iconSize": 48,
        "iris.dock.reserveSpace": true,
        // Glass over the wallpaper, as a Mac's bar, Dock and menus; low power would switch every effect off.
        "performance.lowPower": false, "background.effects.enableBlur": false, "iris.appearance.glass.mode": "wallpaper",
        "iris.appearance.glass.tint": 34,
        "background.widgets.clock.enable": false, // the time is in the menu bar
        "iris.bar.batteryInline": true, "iris.dock.gap": 3,
        "iris.notifications.position": "topRight", "iris.appearance.places.notifications": "apple",
        // Crisp and quick, as a Mac's menus and panels; its desktop menu has no wallpaper picture.
        "iris.appearance.morph": "snap", "iris.appearance.theme.openTime": 80, "iris.desktopMenu.wallpaper": false,
        "iris.appearance.design": "macos", // Apple's system colours, light and dark
        "iris.desktopMenu.items": ["changeWallpaper", "widgets"], // a Mac's desktop menu: no Customize, no power
        "iris.sidebars.left.enable": false, "iris.sidebars.right.enable": false // a Mac has no side panels
    })
    property bool _lookSet: false
    readonly property bool _lookCanSet: root.worn && Config.ready && CompositorService.compositor.length > 0
    on_LookCanSetChanged: if (root._lookCanSet && !root._lookSet) Qt.callLater(root.setSessionLook)
    Component.onCompleted: if (root._lookCanSet) Qt.callLater(root.setSessionLook)

    function setSessionLook(): void {
        if (root._lookSet) return
        root._lookSet = true
        const now = CompositorService.isLabwc ? "labwc" : "tiling"
        const last = String(Config.getNestedValue("iris.sessionLookOf", "") ?? "")
        if (last === now) return
        if (last.length === 0 && now !== "labwc") { Config.setNestedValue("iris.sessionLookOf", now); return }
        let looks = {}
        try { looks = JSON.parse(String(Config.getNestedValue("iris.sessionLooks", "") || "{}")) } catch (e) { looks = {} }
        const leaving = {}
        for (const key of root.sessionLookKeys) leaving[key] = Config.getNestedValue(key, null)
        looks[last.length > 0 ? last : "tiling"] = leaving
        // A look kept before a key joined the list takes the Mac's for it under labwc.
        const next = Object.assign({}, now === "labwc" ? root.macLook : {}, looks[now] ?? {})
        const updates = { "iris.sessionLooks": JSON.stringify(looks), "iris.sessionLookOf": now }
        for (const key of root.sessionLookKeys) if (next[key] !== undefined && next[key] !== null) updates[key] = next[key]
        console.info("[IrisState] session look:", last || "none", "->", now)
        Config.setNestedValues(updates)
    }

    property real levelQuietUntil: 0
    function quietLevels(): void { root.levelQuietUntil = Date.now() + 700 }

    // Screen-local geometry ({x, y, width, height, radius, screen}) of the
    // Island part that last opened a surface, so it can morph out of and back
    // into that exact shape. Transient coordination only; null means "no origin".
    property var morphOrigin: null
    // Who published that origin when it is not the Island (e.g. "left" for a
    // side panel's button). The Island leaves a foreign origin alone on open and
    // close; the morph surface clears it once it has fully collapsed.
    property string morphOwner: ""
    // Asks the focused Island to open a page ("media", "desktop", "activity",
    // "tray", "tools") from a surface that is not the Island (card, floating bubble).
    property string islandPageRequest: ""
    // A bubble's own card: { kind, x, y, width, height, radius, screen, source }
    // with the screen-local rect of the bubble it grows out of; `source` names
    // that bubble ("island-<slot>" or "float-<slot>") so it can hide meanwhile.
    property var bubbleCard: null
    // The Island's desktop page is being arranged in place (iRiS Studio).
    property bool arrange: false
    // The Dock's body per output, so the chassis field draws it in the same pass
    // as the frame and the Island instead of the Dock carrying a second surface.
    property var dockBody: ({})
    // Arranging the Control Center in place; closing the panel ends it.
    property bool controlEdit: false
    property string controlTab: "controls"
    // The lock screen rehearsal: the same surface, editable, with no PAM behind it.
    property bool lockEdit: false
    property string lockSelection: ""
    // The quick-controls tab `inir iris lock select:<key>/<tab>` asks the selected lock widget to show.
    property string lockWidgetTab: ""
    property string lockPage: "scene"
    // The lock rehearsal shown without its handles, asked for by `inir iris lock peek` (the eye is held instead).
    property bool lockPeek: false
    // iRiS is being edited in place: every piece is grabbable, the edit bar
    // holds the pieces, the look and the sizes, and Done ends it.
    property bool edit: false
    // What the edit bar is inspecting: a piece slot ("extra:vitals", "left",
    // "app:kitty"), a surface ("island", "dock", "cards"…) or "" for the family.
    property string editSelection: ""
    // A Studio target the edit bar should inspect ("" = keep what it shows).
    property string editTarget: ""
    property int chassisEpoch: 0
    onEditChanged: {
        if (!edit) { editSelection = ""; editTarget = "" }
        else {
            GlobalStates.settingsOverlayOpen = false
            arrange = false
            islandPageRequest = ""
            if (GlobalStates.widgetEditMode) GlobalStates.setWidgetEditMode(false)
        }
        if (edit && studioOpen) studioOpen = false
    }
    onEditSelectionChanged: if (editSelection.length > 0) editTarget = ""
    onEditTargetChanged: if (editTarget.length > 0) editSelection = ""
    // The in-place editors: leaving the family ends them, or they are destroyed open and come back open when it returns.
    function endEditing(): void {
        lockEdit = false
        edit = false
        controlEdit = false
    }
    onControlEditChanged: if (!controlEdit) controlTab = "controls"
    // iRiS Studio, the panel form of Customize, is open. It and Customize on the shell never show together.
    property bool studioOpen: false
    onStudioOpenChanged: if (studioOpen && edit) edit = false
    // IrisDesktopMenu popups that exist now. A host that holds the keyboard exclusively lets go while one is up: Niri
    // keeps exclusive focus on the layer that took it first, and a menu over Settings never got its arrows or Esc.
    property int menusUp: 0
    // Customize, in the form the person chose (iris.appearance.customize), on a target ("" = where it was).
    function openCustomize(target): void {
        const wanted = String(target ?? "")
        if (String(Config.options?.iris?.appearance?.customize ?? "shell") === "studio") {
            studioTarget = wanted
            studioOpen = true
        } else {
            editTarget = wanted
            edit = true
        }
    }
    // A target Studio should show when it opens or is already open ("" = keep).
    property string studioTarget: ""
    // Asks whichever bubble shows this kind (floating first, then the Island)
    // to open its card; IPC and keyboard paths use it.
    property string bubbleCardRequest: ""
    // A floating piece asked to open its own menu, by kind (IPC).
    property string bubbleMenuRequest: ""
    // A bubble being carried: { slot, kind, screen, x, y (screen-local centre),
    // size, released }. The bubble layer draws it and resolves the drop.
    property var bubbleDrag: null
    // A file held over the Island without a hand (irisDev dropSim): { count, keep, at }.
    property var dropRehearsal: null
    // A notice Settings asks the Island to show as a sample: { kind, at }.
    property var noticeSample: null
    // Per output name: what each bubble slot shows ({ left, right, utility }) and
    // the resting Island's screen-local geometry, published by each Island.
    property var bubbleKinds: ({})
    property var islandGeometry: ({})
    // The open Island's width per output (0 at rest): the geometry above is only written at rest.
    property var islandOpenWidth: ({})
    // Per output: pieces an edge owner carries instead of floating over it ({ island: [...], dock: [...] }).
    property var absorbed: ({})
    // The last place iRiS Settings was asked for: an instance built after another one took the request lands there too.
    property var settingsLastRequest: null
    // iRiS side panel ("left"/"right") that was revealed by resting at its screen
    // edge: it closes when the pointer leaves until a press inside commits it.
    property string sidebarPeek: ""
    // iRiS Dock held on screen by IPC (`inir iris dock show`) until hidden again
    // or an app is chosen from it.
    property bool dockShown: false
    // Spotlight was asked for from the Dock: it grows out of it, until it closes.
    property bool spotlightFromDock: false
    // From the apps in the bar: { screen, x } of their Applications button, in its window. It opens under it.
    property var spotlightFromBar: null
    // Opens an app's windows or menu on the focused Dock: { appId, mode: "windows" | "menu" }.
    property var dockMenuRequest: null
    property var dockSlide: null
    property var dockHome: null
    // A query for Spotlight to type as it opens (IPC); taken and cleared by the palette.
    property string spotlightQuery: ""
    // Orbit: Niri's workspaces and windows as a place to find and go. `orbitQuery` is what it types as it opens.
    property bool orbitOpen: false
    property string orbitQuery: ""
    // The output Orbit opened on when a hot corner asked for one; empty means the focused output. It stays put until the
    // next open, so a leaving Orbit is not pulled to another output.
    property string orbitOutput: ""
    property bool _orbitOutputAsked: false
    // The corner each output's Orbit hot corner is on right now ("" = none), published by the corner itself.
    property var orbitCorners: ({})
    function openOrbit(outputName: string): void {
        orbitOutput = outputName
        _orbitOutputAsked = true
        orbitOpen = true
    }
    onOrbitOpenChanged: {
        if (!orbitOpen) return
        if (!_orbitOutputAsked) orbitOutput = ""
        _orbitOutputAsked = false
        GlobalStates.searchOpen = false
        GlobalStates.wallpaperSelectorOpen = false
        GlobalStates.wallpaperLauncherOpen = false
    }
    // Whether any output's Island is expanded, published for `inir iris status`.
    property bool islandExpanded: false
    property string islandShape: ""
    property string controlPickerRequest: ""
    property string islandPage: ""

    // What the base opens closes iRiS's own: Orbit gives way to the search and the wallpaper pickers, the Control
    // Center's arranging ends with the panel, Customize with the desktop widget editor.
    Connections {
        target: GlobalStates
        enabled: root.worn
        function onSearchOpenChanged(): void { if (GlobalStates.searchOpen) root.orbitOpen = false }
        function onWallpaperSelectorOpenChanged(): void { if (GlobalStates.wallpaperSelectorOpen) root.orbitOpen = false }
        function onWallpaperLauncherOpenChanged(): void { if (GlobalStates.wallpaperLauncherOpen) root.orbitOpen = false }
        function onControlPanelOpenChanged(): void { if (!GlobalStates.controlPanelOpen) root.controlEdit = false }
        function onWidgetEditModeChanged(): void { if (GlobalStates.widgetEditMode) root.edit = false }
        function onSessionOpenChanged(): void { if (!GlobalStates.sessionOpen) root.sessionActionRequest = "" }
    }

    // The lock shows seconds while it is rehearsed unlocked, so the clock ticks each second meanwhile.
    Binding {
        target: GlobalStates
        property: "clockShowsSeconds"
        when: root.worn
        value: root.lockEdit && (Config.options?.iris?.lock?.type?.seconds ?? false)
    }
}
