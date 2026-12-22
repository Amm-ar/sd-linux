import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// While a menu is open: an invisible layer over everything but the menu bar. A click on it closes the menu (and goes no
// further, as on a Mac); the menu bar stays uncovered, so another of its items opens its own menu at once.
PanelWindow {
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.menu.length > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "sd-shell:menu-catcher"
    anchors { top: true; bottom: true; left: true; right: true }
    margins.top: Theme.menuBarHeight
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: Shell.menu = ""
    }
}
