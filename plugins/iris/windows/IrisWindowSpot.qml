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
    property bool plain: false // no struts and no centring that would move a column elsewhere
    property var places: ({}) // output: { id, appId, x, y, width } inside the space the bar leaves free
    property var _rows: ({}) // workspace: how its row stood last time

    function on(output: string): var { return root.wanted && !NiriService.inOverview ? root.places[output] ?? null : null }

    function _currentOn(output: string): var {
        const ws = (NiriService.allWorkspaces ?? []).find(w => w.output === output && w.is_active)
        return ws ? (NiriService.windows ?? []).find(w => w.id === ws.active_window_id && w.workspace_id === ws.id) ?? null : null
    }
    function _place(output: string, width: real): var {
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
        // To the screen's edges there is no gap to stand in.
        if (x === null || mine > room - 2 * 18) return null
        let y = root.gaps
        for (const tile of tiles)
            if (tile.layout.pos_in_scrolling_layout[0] === at[0] && tile.layout.pos_in_scrolling_layout[1] < at[1])
                y += tile.layout.tile_size[1] + root.gaps
        return { id: win.id, appId: String(win.app_id ?? ""), x: Math.round(x), y: Math.round(y), width: Math.round(mine) }
    }
    function _read(): void {
        const next = {}
        if (root.wanted && root.plain && root.gaps >= 18)
            for (const screen of Quickshell.screens) next[screen.name] = root._place(screen.name, screen.width)
        if (JSON.stringify(next) !== JSON.stringify(root.places)) root.places = next
    }
    onPlainChanged: root._read()
    onGapsChanged: root._read()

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
        command: ["sh", "-c", "cd \"${XDG_CONFIG_HOME:-$HOME/.config}/niri\" && cat config.kdl config.d/*.kdl 2>/dev/null | sed 's://.*$::'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = (find, text) => { const out = []; let m; while ((m = find.exec(text)) !== null) out.push(m[1]); return out }
                const gap = all(/^\s*gaps\s+([\d.]+)/gm, this.text).pop()
                root.gaps = gap ? Math.round(Number(gap)) : 16
                const struts = all(/^\s*struts\s*\{([^}]*)\}/gm, this.text).join("\n")
                const centre = all(/^\s*center-focused-column\s+"([a-z-]+)"/gm, this.text).pop() ?? "never"
                root.plain = !/^\s*(left|right|top|bottom)\s+-?[1-9]/m.test(struts) && centre === "never"
                    && /^\s*always-center-single-column/m.test(this.text)
            }
        }
    }
}
