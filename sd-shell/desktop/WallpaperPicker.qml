import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Wayland
import qs.core

// Change Wallpaper: the pictures in ~/Pictures/Wallpapers as a grid on a sheet; a click puts one on the desktop.
PanelWindow {
    id: root
    required property ShellScreen modelData
    screen: modelData
    visible: (Shell.wallpaperPickerOpen) && screen === Quickshell.screens[0] // one screen only: two would fight over the keyboard
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sd-shell:wallpapers"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }

    MouseArea { anchors.fill: parent; onClicked: Shell.wallpaperPickerOpen = false }
    Rectangle { anchors.fill: parent; color: "#40000000" }

    Rectangle {
        id: sheet
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, 900)
        height: Math.min(parent.height - 120, 600)
        radius: 14
        color: Theme.window
        border.width: 1
        border.color: Theme.hairline
        focus: root.visible
        Keys.onEscapePressed: Shell.wallpaperPickerOpen = false
        MouseArea { anchors.fill: parent } // clicks on the sheet stay on it
        Text {
            x: 20; y: 16
            text: "Wallpaper"
            color: Theme.text; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.Bold
        }
        MouseArea {
            anchors { right: parent.right; top: parent.top; margins: 14 }
            width: 70; height: 26
            onClicked: Shell.wallpaperPickerOpen = false
            Rectangle { anchors.fill: parent; radius: 6; color: Theme.accent }
            Text { anchors.centerIn: parent; text: "Done"; color: "#ffffff"; font.family: Theme.font; font.pixelSize: Theme.textSize; font.weight: Font.DemiBold }
        }
        FolderListModel {
            id: pictures
            folder: root.visible ? "file://" + Quickshell.env("HOME") + "/Pictures/Wallpapers" : "" // read anew on each opening
            nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
            showDirs: false
        }
        GridView {
            anchors { fill: parent; topMargin: 56; leftMargin: 16; rightMargin: 16; bottomMargin: 16 }
            clip: true
            cellWidth: Math.floor(width / 4)
            cellHeight: Math.floor(cellWidth * 0.66)
            model: pictures
            delegate: MouseArea {
                required property string filePath
                width: GridView.view.cellWidth; height: GridView.view.cellHeight
                onClicked: Settings.data.wallpaper = filePath
                Rectangle {
                    anchors.fill: parent; anchors.margins: 5
                    radius: 8
                    color: Theme.grouped
                    border.width: Settings.data.wallpaper === parent.filePath ? 3 : 0
                    border.color: Theme.accent
                    Image {
                        anchors.fill: parent; anchors.margins: parent.border.width
                        source: "file://" + parent.parent.filePath
                        sourceSize: Qt.size(320, 210)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }
        }
    }
}
