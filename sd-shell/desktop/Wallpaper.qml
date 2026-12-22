import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core

// The wallpaper, under everything.
PanelWindow {
    required property ShellScreen modelData
    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "sd-shell:wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.window
    Image {
        anchors.fill: parent
        source: Settings.data.wallpaper ? "file://" + Settings.data.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(parent.width * 1.5, parent.height * 1.5)
        asynchronous: true
    }
}
