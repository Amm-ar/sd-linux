pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland

// Apps and their windows, from labwc's window list (wlr-foreign-toplevel) and the desktop entries.
Singleton {
    id: root
    readonly property var windows: Array.from(ToplevelManager.toplevels.values ?? [])
    readonly property var active: ToplevelManager.activeToplevel
    // Apps by when they were last in front, the latest first (the app switcher's order).
    property var recent: []
    function idOf(window): string { return root.entryFor(window?.appId ?? "")?.id || String(window?.appId ?? "") }
    onActiveChanged: if (root.active) { const id = root.idOf(root.active); root.recent = [id].concat(root.recent.filter(r => r !== id)).slice(0, 40) }
    // Open apps, latest first: each once, with its windows.
    readonly property var openApps: {
        const ids = []
        for (const w of root.windows) { const id = root.idOf(w); if (id && !ids.includes(id)) ids.push(id) }
        return ids.sort((a, b) => { const ia = root.recent.indexOf(a), ib = root.recent.indexOf(b)
            return (ia < 0 ? 999 : ia) - (ib < 0 ? 999 : ib) })
    }
    // Brings an app forward: its last window, shown again if it was minimized (never minimizes, unlike a Dock click).
    function bringForward(appId: string): void {
        const list = root.windowsOf(appId)
        const w = list.find(x => x.activated) ?? list[list.length - 1]
        if (!w) return
        if (w.minimized) w.minimized = false
        w.activate()
    }
    // Desktop entries by id, rebuilt as the list changes (DesktopEntries.byId is not reactive and empty at first).
    readonly property var byId: {
        const map = {}
        for (const entry of Array.from(DesktopEntries.applications.values ?? [])) map[String(entry.id).toLowerCase()] = entry
        return map
    }
    // The exact desktop id first (pinned apps are stored by it), then Quickshell's guess from a window's app id.
    // The shell's own window is System Settings: its name, its icon, and opening it.
    readonly property var settingsApp: ({ id: "sd-settings", name: "System Settings", icon: "org.gnome.Settings",
        execute: () => Shell.openSettings("") })
    function entryFor(appId: string): var {
        if (!appId) return null
        if (/^(org\.)?quickshell$|^sd-settings$/i.test(appId)) return root.settingsApp
        return root.byId[String(appId).toLowerCase()] ?? DesktopEntries.heuristicLookup(appId)
    }
    function nameOf(appId: string): string { return root.entryFor(appId)?.name || appId }
    function iconOf(appId: string): string {
        const entry = root.entryFor(appId)
        return Quickshell.iconPath(entry?.icon || appId, "application-x-executable")
    }
    function windowsOf(appId: string): var {
        const id = String(appId).toLowerCase()
        return root.windows.filter(w => String(w.appId).toLowerCase() === id
            || String(root.entryFor(w.appId)?.id ?? "").toLowerCase() === id)
    }
    function launch(appId: string): void { root.run(root.entryFor(appId)) }
    // A file, a folder or a link, opened by its app, in a scope of its own too.
    function open(target: string): void {
        Quickshell.execDetached(["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice", "--", "xdg-open", target])
    }
    // An app started in a systemd scope of its own: like a Mac's, it never goes down with the shell (a restart of
    // sd-shell.service took the apps it had opened with it).
    function run(entry): void {
        if (!entry) return
        const command = Array.from(entry.command ?? [])
        if (entry === root.settingsApp || command.length === 0) { entry.execute(); return }
        const unit = "app-sd-" + String(entry.id).replace(/[^A-Za-z0-9_.-]/g, "_") + "-" + Date.now()
        Quickshell.execDetached({ command: ["systemd-run", "--user", "--scope", "--quiet", "--collect", "--slice=app.slice",
            "--unit=" + unit, "--"].concat(command), workingDirectory: entry.workingDirectory || Quickshell.env("HOME") })
    }
    // A click on a Dock icon, as a Mac's: opens it, brings it forward, or puts the front window away.
    function activate(appId: string): void {
        const list = root.windowsOf(appId)
        if (list.length === 0) { root.launch(appId); return }
        const front = list.find(w => w.activated)
        if (front && list.length === 1) { front.minimized = true; return }
        const next = list.find(w => !w.activated) ?? list[0]
        if (next.minimized) next.minimized = false
        next.activate()
    }
}
