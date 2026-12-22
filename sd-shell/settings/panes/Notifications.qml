import QtQuick
import qs.core
import qs.settings
import qs.notifications

// Notifications: Do Not Disturb, and the ones waiting in Notification Center.
Column {
    spacing: 20
    Group {
        title: "Focus"
        Field { label: "Do Not Disturb"; detail: "Banners stay quiet; urgent ones still show"
            Switch { on: Notifications.doNotDisturb; onToggled: v => Notifications.doNotDisturb = v } }
    }
    Group {
        title: "Notification Center"
        Field { label: "Waiting"; detail: "Click the clock in the menu bar to see them"
            Row { spacing: 10
                Value { anchors.verticalCenter: parent.verticalCenter; text: Array.from(Notifications.list ?? []).length }
                Button { text: "Clear All"; onClicked: Array.from(Notifications.list ?? []).forEach(n => Notifications.dismiss(n)) } } }
    }
}
