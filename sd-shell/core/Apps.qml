pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland

// Apps and their windows, from labwc's window list (wlr-foreign-toplevel) and the desktop entries.
Singleton {
    id: root
    readonly property var windows: Array.from(ToplevelManager.toplevels.values ?? [])
    readonly property var active: ToplevelManager.activeToplevel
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
    function launch(appId: string): void { root.entryFor(appId)?.execute() }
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
