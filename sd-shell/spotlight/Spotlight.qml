import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// Spotlight, as on a Mac: a search field high on the screen, the results under it by kind (top hit, applications,
// System Settings, documents, calculator, the web). Up and down choose, Return opens, Esc or a click outside closes.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.spotlightOpen && screen === Quickshell.screens[0]
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:spotlight"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }

    property string query: ""
    property int current: 0
    property var files: []
    readonly property var apps: Array.from(DesktopEntries.applications.values ?? []).filter(e => !e.noDisplay)

    function score(text: string, q: string): int {
        const t = String(text ?? "").toLowerCase()
        if (!t) return 0
        if (t === q) return 100
        if (t.startsWith(q)) return 80
        if (t.split(/[\s._-]+/).some(w => w.startsWith(q))) return 60
        return t.includes(q) ? 30 : 0
    }
    // A sum or a product, only digits and operators: worked out as the calculator does.
    function sum(q: string): string {
        const text = q.replace(/×/g, "*").replace(/÷/g, "/").replace(/,/g, ".").replace(/\^/g, "**")
        if (!/^[\d\s.+\-*/()%]+$/.test(text) || !/\d\s*[-+*/%]/.test(text)) return ""
        try {
            const value = Function("\"use strict\"; return (" + text + ")")()
            return Number.isFinite(value) ? String(Math.round(value * 1e10) / 1e10) : ""
        } catch (e) { return "" }
    }
    readonly property var results: {
        const q = root.query.trim().toLowerCase()
        if (!q) return []
        const out = []
        const sum = root.sum(q)
        if (sum) out.push({ kind: "Calculator", name: q + " = " + sum, icon: "accessories-calculator", run: () => Quickshell.execDetached(["wl-copy", sum]) })
        const apps = root.apps.map(e => ({ e: e, s: Math.max(root.score(e.name, q), root.score(e.genericName, q) - 10,
                Array.from(e.keywords ?? []).some(k => String(k).toLowerCase().startsWith(q)) ? 40 : 0) }))
            .filter(a => a.s > 0).sort((a, b) => b.s - a.s || String(a.e.name).localeCompare(String(b.e.name))).slice(0, 8)
            .map(a => ({ kind: "Applications", name: a.e.name, icon: a.e.icon, run: () => a.e.execute() }))
        const panes = Panes.list.filter(p => root.score(p.title, q) > 0 || p.words.some(w => w.startsWith(q))).slice(0, 4)
            .map(p => ({ kind: "System Settings", name: p.title, icon: "", glyph: p.glyph, tint: p.tint, run: () => Shell.openSettings(p.id) }))
        const docs = root.files.map(f => ({ kind: "Documents", name: f.split("/").pop(), detail: f.replace(Quickshell.env("HOME"), "~"),
            icon: f.endsWith("/") ? "folder" : "text-x-generic", run: () => Quickshell.execDetached(["xdg-open", f.replace(/\/$/, "")]) }))
        if (apps.length > 0) out.push(Object.assign({}, apps[0], { kind: "Top Hit" }))
        out.push(...apps.slice(1), ...panes, ...docs)
        out.push({ kind: "Web", name: "Search the web for “" + root.query.trim() + "”", icon: "web-browser",
            run: () => Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(root.query.trim())]) })
        return out
    }
    function open(i: int): void {
        const r = root.results[i]
        if (!r) return
        Shell.spotlightOpen = false
        r.run()
    }

    onVisibleChanged: if (visible) { field.text = ""; root.files = []; field.forceActiveFocus() }
    onQueryChanged: { root.current = 0; finder.running = false; if (root.query.trim().length >= 2) seek.restart(); else root.files = [] }
    Timer { id: seek; interval: 250; onTriggered: finder.running = true }
    // Files in the home folder whose name holds the words: hidden folders left out, five levels at most.
    Process {
        id: finder
        command: ["sh", "-c", "find \"$HOME\" -maxdepth 5 \\( -name '.*' -prune \\) -o -iname \"*$1*\" -print 2>/dev/null | head -n 10", "sd-find", root.query.trim()]
        stdout: StdioCollector { onStreamFinished: root.files = text.split("\n").filter(l => l.length > 0) }
    }

    MouseArea { anchors.fill: parent; onClicked: Shell.spotlightOpen = false }

    Rectangle {
        id: box
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.22)
        width: 680
        height: 52 + (root.results.length > 0 ? list.height + 1 : 0)
        radius: 14
        color: Theme.popover
        border.width: 1
        border.color: Theme.hairline
        opacity: root.visible ? 1 : 0
        scale: root.visible ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }
        Symbol { x: 16; y: 13; text: "search"; size: 26; color: Theme.textSecondary }
        TextInput {
            id: field
            x: 52; y: 0; width: parent.width - 68; height: 52
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; font.family: Theme.font; font.pixelSize: 22
            onTextChanged: root.query = text
            Keys.onEscapePressed: Shell.spotlightOpen = false
            Keys.onReturnPressed: root.open(root.current)
            Keys.onEnterPressed: root.open(root.current)
            Keys.onDownPressed: root.current = Math.max(0, Math.min(Math.min(14, root.results.length) - 1, root.current + 1))
            Keys.onUpPressed: root.current = Math.max(0, root.current - 1)
            Text { visible: field.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: "Spotlight Search"
                color: Theme.textTertiary; font: field.font }
        }
        Rectangle { visible: root.results.length > 0; y: 52; width: parent.width; height: 1; color: Theme.hairline }
        Column {
            id: list
            y: 53
            width: parent.width
            topPadding: 6; bottomPadding: 6
            Repeater {
                model: root.results.slice(0, 14)
                delegate: Column {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width
                    readonly property bool first: row.index === 0 || root.results[row.index - 1].kind !== row.modelData.kind
                    Text {
                        visible: row.first
                        x: 16; height: 22; verticalAlignment: Text.AlignBottom
                        text: row.modelData.kind
                        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                    }
                    MouseArea {
                        width: list.width; height: 30
                        hoverEnabled: true
                        onEntered: root.current = row.index
                        onClicked: root.open(row.index)
                        Rectangle { anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; radius: 6
                            color: root.current === row.index ? Theme.accent : "transparent" }
                        Image {
                            visible: !row.modelData.glyph
                            x: 16; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22
                            source: row.modelData.glyph ? "" : Quickshell.iconPath(row.modelData.icon || "", "application-x-executable")
                            sourceSize: Qt.size(44, 44)
                        }
                        Rectangle {
                            visible: !!row.modelData.glyph
                            x: 16; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; radius: 5
                            color: row.modelData.tint ?? Theme.accent
                            Symbol { anchors.centerIn: parent; text: row.modelData.glyph ?? ""; size: 15; fill: 1; color: "#ffffff" }
                        }
                        Text {
                            x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 62
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: row.modelData.name + (row.modelData.detail ? "   —   " + row.modelData.detail : "")
                            color: root.current === row.index ? "#ffffff" : Theme.text
                            font.family: Theme.font; font.pixelSize: Theme.textSize
                        }
                    }
                }
            }
        }
    }
}
