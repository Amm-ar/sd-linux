import QtQuick
import qs.core
// A box of rows on System Settings' page, as the Mac groups them: white, rounded, hairlines between rows.
Column {
    id: root
    property string title: ""
    property string footer: ""
    default property alias rows: box.data
    width: parent?.width ?? 0
    spacing: 6
    Text { visible: root.title.length > 0; x: 2; text: root.title; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold }
    Rectangle {
        width: root.width
        height: box.implicitHeight
        radius: 10
        color: Theme.grouped
        border.width: 1
        border.color: Theme.hairline
        Column { id: box; width: parent.width }
    }
    Text { visible: root.footer.length > 0; x: 2; width: root.width - 4; wrapMode: Text.Wrap; text: root.footer
        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
}
