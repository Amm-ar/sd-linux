import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs.core
import qs.settings

// Wallpaper: the one in use, large, then the pictures in ~/Pictures/Wallpapers to choose from.
Column {
    id: root
    spacing: 20
    Rectangle {
        width: parent.width; height: Math.round(width * 0.35); radius: 10; clip: true
        color: Theme.grouped; border.width: 1; border.color: Theme.hairline
        Image { anchors.fill: parent; anchors.margins: 1; source: Settings.data.wallpaper ? "file://" + Settings.data.wallpaper : ""
            sourceSize: Qt.size(800, 300); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    }
    Text { text: "Pictures"; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold }
    FolderListModel {
        id: pictures
        folder: "file://" + Quickshell.env("HOME") + "/Pictures/Wallpapers"
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
        showDirs: false
    }
    Flow {
        width: parent.width
        spacing: 10
        Repeater {
            model: pictures
            delegate: MouseArea {
                required property string filePath
                width: Math.floor((root.width - 30) / 4); height: Math.round(width * 0.62)
                onClicked: Settings.data.wallpaper = filePath
                Rectangle {
                    anchors.fill: parent; radius: 7; clip: true
                    color: Theme.grouped
                    border.width: Settings.data.wallpaper === parent.filePath ? 3 : 0; border.color: Theme.accent
                    Image { anchors.fill: parent; anchors.margins: parent.border.width; source: "file://" + parent.parent.filePath
                        sourceSize: Qt.size(240, 150); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }
            }
        }
    }
}
