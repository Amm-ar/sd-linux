pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.iris.style
import qs.modules.iris.components
import qs.modules.iris.state

// The bar's first corner, where a Mac keeps its menu: about this computer, settings, sleep, restart, shut down, lock,
// log out. Restart, shut down and log out ask on the session screen first.
MouseArea {
    id: root

    property string kind: ""
    property bool light: false
    property var backdrop: null
    property bool vertical: false
    property real size: 32
    property real face: 18

    readonly property real d: IrisStyle.density
    readonly property bool sessionAvailable: (Config.options?.iris?.modules?.sessionScreen ?? true)
        && (Config.options?.enabledPanels ?? []).includes("irisSessionScreen")

    property bool debian: false
    readonly property string logo: root.debian ? "/usr/share/desktop-base/debian-logos/logo.svg" : "distributor-logo"
    FileView { path: "/usr/share/desktop-base/debian-logos/logo.svg"; printErrors: false; onLoaded: root.debian = true }

    implicitWidth: vertical ? size : Math.round(size * 1.1)
    implicitHeight: size
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    Accessible.role: Accessible.Button
    Accessible.name: Translation.tr("System")

    function ask(action: string): void {
        if (!root.sessionAvailable) { GlobalStates.sessionOpen = true; return }
        IrisState.sessionActionRequest = action
        GlobalStates.sessionOpen = true
    }
    function rows(): var {
        return [
            { text: Translation.tr("About This Computer"), iconName: "info", action: () => GlobalStates.openSettingsAt("about", "") },
            { type: "separator" },
            { text: Translation.tr("System Settings…"), iconName: "settings", action: () => GlobalStates.openSettings() },
            { type: "separator" },
            { text: Translation.tr("Sleep"), iconName: "bedtime", action: () => Session.suspend() },
            { text: Translation.tr("Restart…"), iconName: "restart_alt", action: () => root.ask("reboot") },
            { text: Translation.tr("Shut Down…"), iconName: "power_settings_new", action: () => root.ask("poweroff") },
            { type: "separator" },
            { text: Translation.tr("Lock Screen"), iconName: "lock", action: () => Session.lock() },
            { text: Translation.tr("Log Out…"), iconName: "logout", action: () => root.ask("logout") }
        ]
    }
    onClicked: {
        if (menu.active) { menu.close(); return }
        menu.model = root.rows()
        menu.requestOpen()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.round(root.size * 0.9)
        height: Math.round(root.size * 0.8)
        radius: Math.round(6 * root.d)
        color: IrisStyle.fillHoverOf(root.light ? IrisStyle.inkOnLight : IrisStyle.text)
        opacity: root.containsMouse || menu.active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: IrisStyle.duration(120); easing.type: IrisStyle.feedbackEasing } }
    }
    SmartAppIcon {
        anchors.centerIn: parent
        // Debian's swirl from desktop-base (every Debian has it), else the theme's own.
        icon: root.logo
        fallback: "start-here"
        iconSize: Math.round(root.face)
        monochrome: true
        color: root.light ? IrisStyle.inkOnLight : IrisStyle.text
    }
    IrisDesktopMenu {
        id: menu
        anchorItem: root
        opensToward: root.vertical ? "right" : "down"
        openerClickable: true
    }
}
