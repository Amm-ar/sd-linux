import QtQuick
import qs.core
// One row of a Group: its name (and a line under it), what it controls at the right, a hairline above all but the first.
Item {
    id: root
    property string label
    property string detail: ""
    property bool first: (parent?.children?.[0] ?? null) === root
    default property alias control: slot.data
    width: parent?.width ?? 0
    height: Math.max(40, words.implicitHeight + 18, slot.childrenRect.height + 14)
    Rectangle { visible: !root.first; x: 12; width: parent.width - 12; height: 1; color: Theme.hairline }
    Column {
        id: words
        anchors { left: parent.left; leftMargin: 12; right: slot.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        Text { width: parent.width; elide: Text.ElideRight; text: root.label; color: Theme.text; font.family: Theme.font; font.pixelSize: 13 }
        Text { visible: root.detail.length > 0; width: parent.width; wrapMode: Text.Wrap; text: root.detail
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 11 }
    }
    Item {
        id: slot
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        width: childrenRect.width; height: childrenRect.height
    }
}
