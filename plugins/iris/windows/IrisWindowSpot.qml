pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.iris.frame

// Where the current window stands on a screen, for the buttons on its edge. Niri tells a tiled window's size and column
// but not how far the workspace is scrolled, so a place is given only where there is one answer: a column alone, one as
// wide as the screen, or the first or last of a full row. From there its scrolling is followed. Before that it is null
// and the bar keeps the buttons.
Singleton {
    id: root

    readonly property bool wanted: CompositorService.isNiri && !CompositorService.isLabwc && (Config.options?.iris?.bar?.windowButtons ?? true)
        && (Config.options?.iris?.bar?.windowButtonsOn ?? "window") === "window"
    property int gaps: 0
    property bool terminalRoom: false // kitty keeps an empty margin the buttons fit in
    // Apps with buttons of their own: how far minimize is from the window's right edge and top. Niri ignores that one,
    // so a button over it does the work.
    readonly property var own: [
        { app: /^firefox|^librewolf|^zen/i, right: 96, top: 22 },
        { app: /^(com\.microsoft\.VSCode|code|codium|VSCodium)/i, right: 80, top: 21 },
        { app: /^(chromium|google-chrome|brave)/i, right: 81, top: 20 },
        { app: /^org\.gnome\.(Evince|seahorse|Evolution|Papers)/, right: 103, top: 23 },
        { app: /^org\.gnome\./, right: 97, top: 23 }
    ]
    // Apps with an empty stretch in their top row: beside what they keep in the corner. Narrow, some keep more there.
    readonly property var roomy: [
        { app: /opencode/i, right: 50, top: 9, below: 800, narrow: 72 },
        { app: /qalculate-qt/i, right: 44, top: 8 },
        { app: /^libreoffice/i, right: 44, top: 2, least: 760 } // its menus reach that far
    ]
    function ownOf(appId: string): var { return root.own.find(entry => entry.app.test(appId)) ?? null }
    property bool plain: false // no struts and no centring that would move a column elsewhere
    // "own" or "inside" (an empty stretch of the app).
    property var places: ({}) // output: { id, appId, mode, at, x, y, width } inside the space the bar leaves free
    property var _rows: ({}) // workspace: how its row stood last time

    function on(output: string): var { return root.wanted && !NiriService.inOverview ? root.places[output] ?? null : null }

    // Maximized to the screen's edges, whatever the bar keeps.
    function fills(output: string, window: var): bool {
        const screen = Quickshell.screens.find(s => s.name === output)
        if (!screen || !window?.layout?.tile_size || window.is_floating) return false
        return window.layout.tile_size[0] >= screen.width - 1
            - IrisFrame.reserve("left", GlobalStates.barOpen, output) - IrisFrame.reserve("right", GlobalStates.barOpen, output)
    }

    // What the bar still has to show for the current window: everything, only minimize, or nothing.
    function leftToBar(output: string, appId: string): string {
        if (CompositorService.isLabwc) return "" // every window has its own title bar there
        if (!root.wanted) return "all"
        return root.on(output) ? "" : root.ownOf(appId) ? "minimize" : "all"
    }

    function _currentOn(output: string): var {
        const ws = (NiriService.allWorkspaces ?? []).find(w => w.output === output && w.is_active)
        return ws ? (NiriService.windows ?? []).find(w => w.id === ws.active_window_id && w.workspace_id === ws.id) ?? null : null
    }
    // Niri's own rules for how far a row is scrolled (scrolling.rs, compute_new_view_offset): the view stays with the
    // current column as others change around it, and moves only as far as showing a newly current one takes. Followed
    // from a moment when there is one answer. Returns where the current column stands, or null.
    function _follow(win: var, index: int, columns: var, members: var, room: real): var {
        const lefts = []
        columns.reduce((x, width, i) => { lefts[i] = x; return x + width + root.gaps }, 0)
        const indexOf = id => members.findIndex(list => list.includes(id))
        const mine = columns[index], left = lefts[index]
        const before = root._rows[win.workspace_id]
        const pad = Math.max(0, Math.min(root.gaps, (room - mine) / 2))
        const atLeft = left - pad, atRight = left + mine + pad - room
        let view = null, opened = before?.opened ?? null
        if (columns.length === 1) {
            view = -(room - mine) / 2
            opened = null
        } else if (before) {
            const was = indexOf(before.id)
            if (before.id !== win.id && was < 0 && opened?.id === before.id && opened.from === win.id) {
                view = left + opened.offset // closed right after it opened: back as it was
                opened = null
            } else {
                // The column that was current keeps its place; carried along the row, the view does.
                const moved = before.id === win.id && before.count === columns.length && was !== before.index
                // Stacked onto a neighbour or taken off a stack, the one it joined or left is what stays put.
                const stayed = before.id === win.id && before.count !== columns.length
                    ? (before.members[before.index] ?? []).concat(members[index]).find(id => id !== win.id && indexOf(id) >= 0
                        && before.members.some(list => list.includes(id))) : undefined
                let from = stayed !== undefined ? lefts[indexOf(stayed)] - before.lefts[before.members.findIndex(list => list.includes(stayed))] + before.view
                    : moved ? before.view : was >= 0 ? lefts[was] + before.offset : before.view
                if (before.id !== win.id) opened = before.count < columns.length && was >= 0 ? { id: win.id, from: before.id, offset: before.offset } : null
                view = from <= atLeft + 0.5 && from >= atRight - 0.5 ? from
                    : Math.abs(from - atLeft) <= Math.abs(from - atRight) ? atLeft : atRight
            }
        } else if (atRight >= atLeft - 1 || index === 0 && lefts[columns.length - 1] + columns[columns.length - 1] + root.gaps * 2 >= room - 1) {
            view = atLeft
        } else if (index === columns.length - 1 && left + mine + root.gaps * 2 >= room - 1) {
            view = atRight
        }
        if (view === null) return null
        root._rows[win.workspace_id] = { id: win.id, index: index, count: columns.length, view: view, offset: view - left, opened: opened,
            members: members, lefts: lefts, widths: columns.map(w => Math.round(w)) }
        memory.keep()
        return left - view
    }
    function _place(output: string, width: real, height: real): var {
        const win = root._currentOn(output)
        const at = win?.layout?.pos_in_scrolling_layout
        if (!at || win.is_floating) return null
        const room = width - IrisFrame.reserve("left", GlobalStates.barOpen, output) - IrisFrame.reserve("right", GlobalStates.barOpen, output)
        const tiles = (NiriService.windows ?? []).filter(w => w.workspace_id === win.workspace_id && !w.is_floating && w.layout?.pos_in_scrolling_layout)
        const columns = [], members = []
        for (const tile of tiles) {
            const i = tile.layout.pos_in_scrolling_layout[0] - 1
            columns[i] = Math.max(columns[i] ?? 0, tile.layout.tile_size[0])
            members[i] = (members[i] ?? []).concat(tile.id).sort()
        }
        const mine = columns[at[0] - 1]
        const x = root._follow(win, at[0] - 1, columns, members, room)
        if (x === null) return null
        const own = root.ownOf(String(win.app_id ?? ""))
        const filled = mine > room - 2 * 18
        const roomy = win.app_id === "kitty" && root.terminalRoom ? { right: 8, top: 4 }
            : root.roomy.find(entry => entry.app.test(String(win.app_id ?? ""))) ?? null
        // Over an app not known to have room they would cover something: the bar keeps them.
        if (!own && (!roomy || mine < (roomy.least ?? 0))) return null
        const mode = own ? "own" : "inside"
        const right = own ? own.right : mine < (roomy.below ?? 0) ? roomy.narrow : roomy.right
        // Full screen shows the app alone.
        const open = height - IrisFrame.reserve("top", GlobalStates.barOpen, output) - IrisFrame.reserve("bottom", GlobalStates.barOpen, output)
        if (win.layout.tile_size[1] > open + 1) return null
        let y = filled && win.layout.tile_size[1] > open - root.gaps ? 0 : root.gaps
        for (const tile of tiles)
            if (tile.layout.pos_in_scrolling_layout[0] === at[0] && tile.layout.pos_in_scrolling_layout[1] < at[1])
                y += tile.layout.tile_size[1] + root.gaps
        // A window floating over that corner would have these drawn on it.
        const corner = { x: x + mine - 130, y: y - root.gaps, width: 130, height: root.gaps + 40 }
        if ((NiriService.windows ?? []).some(w => {
            const pos = w.layout?.tile_pos_in_workspace_view, size = w.layout?.tile_size
            return w.is_floating && w.workspace_id === win.workspace_id && pos && size
                && pos[0] < corner.x + corner.width && pos[0] + size[0] > corner.x && pos[1] < corner.y + corner.height && pos[1] + size[1] > corner.y
        })) return null
        return { id: win.id, appId: String(win.app_id ?? ""), mode: mode, at: { right: right, top: (own ?? roomy).top }, x: Math.round(x), y: Math.round(y), width: Math.round(mine) }
    }
    // Kept for the session, so a restarted shell still knows. What changed meanwhile is not followed: that row starts anew.
    FileView {
        id: memory
        property bool loaded: false
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/inir-window-rows.json`
        blockLoading: true
        printErrors: false
        function keep(): void { if (memory.loaded) keeper.restart() }
        function recall(): void {
            if (memory.loaded || !NiriService.modelReady) return
            let kept = {}
            try { kept = JSON.parse(memory.text() || "{}") } catch (error) {}
            for (const ws of NiriService.allWorkspaces ?? []) {
                const row = kept[ws.id]
                if (!row || row.id !== ws.active_window_id) continue
                const widths = []
                for (const w of NiriService.windows ?? []) {
                    const at = w.layout?.pos_in_scrolling_layout
                    if (w.workspace_id === ws.id && !w.is_floating && at) widths[at[0] - 1] = Math.round(Math.max(widths[at[0] - 1] ?? 0, w.layout.tile_size[0]))
                }
                if (JSON.stringify(widths) === JSON.stringify(row.widths)) root._rows[ws.id] = row
            }
            memory.loaded = true
        }
    }
    Timer { id: keeper; interval: 500; onTriggered: memory.setText(JSON.stringify(root._rows)) }

    function _read(): void {
        memory.recall()
        if (!memory.loaded) return
        const next = {}
        if (root.wanted && root.plain)
            for (const screen of Quickshell.screens) next[screen.name] = root._place(screen.name, screen.width, screen.height)
        if (JSON.stringify(next) !== JSON.stringify(root.places)) root.places = next
    }
    onPlainChanged: root._read()
    onGapsChanged: root._read()
    onTerminalRoomChanged: root._read()

    Connections {
        target: NiriService
        enabled: root.wanted
        function onWindowsChanged(): void { Qt.callLater(root._read) }
        function onAllWorkspacesChanged(): void { Qt.callLater(root._read) }
        function onConfigLoadFinished(ok: bool): void { if (ok) reader.running = true }
    }

    onWantedChanged: if (root.wanted) reader.running = true
    Component.onCompleted: if (root.wanted) reader.running = true
    Process {
        id: reader
        // Comments out, then what the layout says. The last one read wins, as in niri.
        command: ["sh", "-c", "cd \"${XDG_CONFIG_HOME:-$HOME/.config}\" && cat niri/config.kdl niri/config.d/*.kdl 2>/dev/null | sed 's://.*$::'; sed -n 's/^window_\\(margin\\|padding\\)_width /kitty-&/p' kitty/kitty.conf 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = (find, text) => { const out = []; let m; while ((m = find.exec(text)) !== null) out.push(m[1]); return out }
                const gap = all(/^\s*gaps\s+([\d.]+)/gm, this.text).pop()
                root.gaps = gap ? Math.round(Number(gap)) : 16
                // In points. The buttons need about 24 px.
                const kitty = all(/^kitty-window_(?:margin|padding)_width\s+([\d.]+)/gm, this.text)
                root.terminalRoom = kitty.reduce((sum, points) => sum + Number(points), 0) * 96 / 72 >= 24
                const struts = all(/^\s*struts\s*\{([^}]*)\}/gm, this.text).join("\n")
                const centre = all(/^\s*center-focused-column\s+"([a-z-]+)"/gm, this.text).pop() ?? "never"
                root.plain = !/^\s*(left|right|top|bottom)\s+-?[1-9]/m.test(struts) && centre === "never"
                    && /^\s*always-center-single-column/m.test(this.text)
            }
        }
    }

    // Apps with a title bar of their own draw the buttons the desktop asks for; left at GNOME's default that is close alone.
    Process {
        running: root.wanted && root.plain
        command: ["sh", "-c", "[ \"$(gsettings get org.gnome.desktop.wm.preferences button-layout)\" = \"'appmenu:close'\" ] && gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close'"]
    }
}
