import QtQuick
import qs.core
import qs.settings

// Desktop & Dock: the Dock's size and its dots, and what the desktop shows.
Column {
    spacing: 20
    Group {
        title: "Dock"
        Field { label: "Size"; Slider { from: 32; to: 72; step: 2; value: Settings.data.dockIconSize; onMoved: v => Settings.data.dockIconSize = Math.round(v) } }
        Field { label: "Show indicators for open applications"; Switch { on: Settings.data.dockDots; onToggled: v => Settings.data.dockDots = v } }
        Field { label: "Position on screen"; Value { text: "Bottom" } }
    }
    Group {
        title: "Desktop"
        Field { label: "Show items on the desktop"; detail: "What is in your Desktop folder"; Switch { on: Settings.data.desktopIcons; onToggled: v => Settings.data.desktopIcons = v } }
        Field { label: "Wallpaper"; Button { text: "Choose…"; onClicked: Shell.openSettings("wallpaper") } }
    }
}
