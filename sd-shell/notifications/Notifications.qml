pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification server: every notification is kept (for the Notification Center) and the new ones show as banners.
Singleton {
    id: root
    readonly property var list: server.trackedNotifications.values
    property var banners: []
    property bool doNotDisturb: false

    function dismiss(n): void { root.banners = root.banners.filter(b => b !== n); n?.dismiss() }
    function hideBanner(n): void { root.banners = root.banners.filter(b => b !== n) }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true
            n.closed.connect(() => root.hideBanner(n)) // closed by its app, or dismissed: its banner goes too
            if (root.doNotDisturb && n.urgency !== NotificationUrgency.Critical) return
            root.banners = [n].concat(root.banners).slice(0, 4)
        }
    }
}
