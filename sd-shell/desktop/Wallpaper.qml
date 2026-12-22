import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.bar

// The desktop: the wallpaper, and what is in ~/Desktop as icons in a column from the top right, as on a Mac. A click
// selects, a double click opens; right-click on an icon or on the desktop for their menus.
PanelWindow {
    id: desk
    required property ShellScreen modelData
    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "sd-shell:wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: Theme.window

    readonly property string home: Quickshell.env("HOME")
    readonly property string folder: desk.home + "/Desktop"
    property string selected: ""
    function run(command: var): void { Quickshell.execDetached(command) }
    function iconFor(name: string, isDir: bool, suffix: string): string {
        if (isDir) return "folder"
        if (suffix === "desktop") return Apps.entryFor(name.replace(/\.desktop$/, ""))?.icon || "application-x-executable"
        const kinds = { pdf: "application-pdf", txt: "text-x-generic", md: "text-x-generic", xlsx: "x-office-spreadsheet",
            ods: "x-office-spreadsheet", csv: "x-office-spreadsheet", docx: "x-office-document", odt: "x-office-document",
            pptx: "x-office-presentation", png: "image-x-generic", jpg: "image-x-generic", jpeg: "image-x-generic",
            svg: "image-x-generic", zip: "package-x-generic", gz: "package-x-generic", mp4: "video-x-generic", mp3: "audio-x-generic" }
        return kinds[suffix.toLowerCase()] ?? "text-x-generic"
    }
    function labelFor(name: string, suffix: string): string {
        return suffix === "desktop" ? (Apps.entryFor(name.replace(/\.desktop$/, ""))?.name || name.replace(/\.desktop$/, "")) : name
    }
    function open(path: string, name: string, suffix: string): void {
        if (suffix === "desktop") { Apps.launch(name.replace(/\.desktop$/, "")); return }
        Apps.open(path)
    }

    Image {
        anchors.fill: parent
        source: Settings.data.wallpaper ? "file://" + Settings.data.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(parent.width * 1.5, parent.height * 1.5)
        asynchronous: true
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            desk.selected = ""
            if (mouse.button !== Qt.RightButton) return
            deskMenu.at = Qt.point(mouse.x, mouse.y)
            Shell.toggleMenu("desk")
        }
    }
    Menu {
        id: deskMenu
        key: "desk"
        opener: desk.contentItem
        rows: [
            { text: "New Folder", action: () => desk.run(["sh", "-c", 'd="$1/untitled folder"; n=2; while [ -e "$d" ]; do d="$1/untitled folder $n"; n=$((n+1)); done; mkdir -p "$d"', "sh", desk.folder]) },
            { separator: true },
            { text: "Change Wallpaper…", action: () => Shell.wallpaperPickerOpen = true },
            { separator: true },
            { text: "Sort By Name", action: () => files.sortField = FolderListModel.Name },
            { text: "Sort By Kind", action: () => files.sortField = FolderListModel.Type },
            { text: "Sort By Date Modified", action: () => files.sortField = FolderListModel.Time }
        ]
    }

    // ~/Desktop is made first if missing: a model pointed at a missing folder lists the shell's working directory.
    Process {
        running: true
        command: ["mkdir", "-p", desk.folder]
        onExited: files.folder = "file://" + desk.folder
    }
    FolderListModel {
        id: files
        folder: ""
        showDirsFirst: false
        showHidden: false
        sortField: FolderListModel.Name
    }
    // A column from the top right, the next one to its left, as a Mac lays out its desktop.
    readonly property int cellW: 96
    readonly property int cellH: 92
    readonly property int perColumn: Math.max(1, Math.floor((desk.height - Theme.menuBarHeight - 110) / desk.cellH))
    Repeater {
        model: Settings.data.desktopIcons ? files : null
        delegate: MouseArea {
            id: item
            required property int index
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            // The model's fileSuffix is all after the first dot (gnome.Nautilus.desktop): the last part only.
            readonly property string fileSuffix: item.fileIsDir ? "" : (item.fileName.includes(".") ? item.fileName.split(".").pop() : "")
            readonly property bool chosen: desk.selected === item.filePath
            x: desk.width - 16 - desk.cellW * (Math.floor(item.index / desk.perColumn) + 1)
            y: Theme.menuBarHeight + 12 + desk.cellH * (item.index % desk.perColumn)
            width: desk.cellW
            height: desk.cellH
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                desk.selected = item.filePath
                if (mouse.button !== Qt.RightButton) return
                itemMenu.at = Qt.point(mouse.x, mouse.y)
                Shell.toggleMenu("file:" + item.filePath)
            }
            onDoubleClicked: desk.open(item.filePath, item.fileName, item.fileSuffix)
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 2; width: 60; height: 60; radius: 6
                color: item.chosen ? "#40000000" : "transparent"
                border.width: item.chosen ? 1 : 0
                border.color: "#59ffffff"
            }
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6; width: 52; height: 52
                source: Quickshell.iconPath(desk.iconFor(item.fileName, item.fileIsDir, item.fileSuffix), "text-x-generic")
                sourceSize: Qt.size(104, 104)
                fillMode: Image.PreserveAspectFit
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 64
                width: Math.min(desk.cellW - 6, label.implicitWidth + 8)
                height: label.implicitHeight + 2
                radius: 4
                color: item.chosen ? Theme.accent : "transparent"
                Text {
                    id: label
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, desk.cellW - 14)
                    text: desk.labelFor(item.fileName, item.fileSuffix)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideMiddle
                    color: "#ffffff"
                    font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium
                    // A soft shadow, as under the Mac's desktop labels (a hard one-pixel copy looks jagged at 125%)
                    layer.enabled: !item.chosen
                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#ff000000"; shadowBlur: 0.5; shadowVerticalOffset: 1; shadowHorizontalOffset: 0 }
                }
            }
            Menu {
                id: itemMenu
                key: "file:" + item.filePath
                opener: item
                rows: [
                    { text: "Open", action: () => desk.open(item.filePath, item.fileName, item.fileSuffix) },
                    { separator: true },
                    { text: "Move to Trash", action: () => desk.run(["gio", "trash", item.filePath]) }
                ]
            }
        }
    }
}
