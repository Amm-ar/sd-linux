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
// wide as the screen, the first or last of a full row, and any of these while it is resized. Anywhere else it is null
// and the bar keeps the buttons.
Singleton {
    id: root

    readonly property bool wanted: CompositorService.isNiri && (Config.options?.iris?.bar?.windowButtons ?? true)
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
    function ownOf(appId: string): var { return root.own.find(entry => entry.app.test(appId)) ?? null }
    property bool plain: false // no struts and no centring that would move a column elsewhere
    // "own", "inside" (kitty's margin) or "tab" (above the window).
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
        if (!root.wanted) return "all"
        return root.on(output) ? "" : root.ownOf(appId) ? "minimize" : "all"
    }

    function _currentOn(output: string): var {
        const ws = (NiriService.allWorkspaces ?? []).find(w => w.output === output && w.is_active)
        return ws ? (NiriService.windows ?? []).find(w => w.id === ws.active_window_id && w.workspace_id === ws.id) ?? null : null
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
        const mine = columns[at[0] - 1], row = columns.reduce((sum, width) => sum + width + root.gaps, root.gaps)
        const order = JSON.stringify([members, at[0]])
        const before = root._rows[win.workspace_id]
        const right = room - root.gaps - mine
        let x = null, loose = before?.loose ?? false // the row ends short of the edge, so its last column may too
        if (columns.length === 1 || mine >= room - 2 * root.gaps - 1) {
            x = (room - mine) / 2
            loose = false
        } else if (before && before.order === order && before.x !== null && before.count > 1) {
            // Only its width changed: its left edge stays unless it would leave the screen.
            x = before.x >= root.gaps - 1 && before.x <= right + 1 ? before.x : before.x < root.gaps ? root.gaps : right
            loose = at[0] === columns.length && x < right - 1
        } else if (row >= room - 1 && at[0] === 1) {
            x = root.gaps
            loose = false
        } else if (row >= room - 1 && at[0] === columns.length && !loose) {
            x = right
        }
        root._rows[win.workspace_id] = { order: order, x: x, loose: loose, count: columns.length }
        if (x === null) return null
        const own = root.ownOf(String(win.app_id ?? ""))
        const mode = own ? "own" : win.app_id === "kitty" && root.terminalRoom ? "inside" : "tab"
        const filled = mine > room - 2 * 18
        // Filling the screen there is no gap for a tab, and full screen shows the app alone.
        const open = height - IrisFrame.reserve("top", GlobalStates.barOpen, output) - IrisFrame.reserve("bottom", GlobalStates.barOpen, output)
        if (mode === "tab" && (filled || root.gaps < 18) || win.layout.tile_size[1] > open + 1) return null
        let y = filled && win.layout.tile_size[1] > open - root.gaps ? 0 : root.gaps
        for (const tile of tiles)
            if (tile.layout.pos_in_scrolling_layout[0] === at[0] && tile.layout.pos_in_scrolling_layout[1] < at[1])
                y += tile.layout.tile_size[1] + root.gaps
        // A window floating over that corner would have these drawn on it.
        const corner = { x: x + mine - 130, y: y - root.gaps, width: 130, height: root.gaps + 40 }
        if (mode !== "tab" && (NiriService.windows ?? []).some(w => {
            const pos = w.layout?.tile_pos_in_workspace_view, size = w.layout?.tile_size
            return w.is_floating && w.workspace_id === win.workspace_id && pos && size
                && pos[0] < corner.x + corner.width && pos[0] + size[0] > corner.x && pos[1] < corner.y + corner.height && pos[1] + size[1] > corner.y
        })) return null
        return { id: win.id, appId: String(win.app_id ?? ""), mode: mode, at: own ? { right: own.right, top: own.top } : null, x: Math.round(x), y: Math.round(y), width: Math.round(mine) }
    }
    function _read(): void {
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
