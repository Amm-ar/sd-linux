pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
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

    // Hugs the logo, as a Mac's Apple menu sits near the screen's corner.
    implicitWidth: vertical ? size : Math.round(face + 10 * d)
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
        width: root.width
        height: Math.round(root.size * 0.8)
        radius: Math.round(6 * root.d)
        color: IrisStyle.fillHoverOf(root.light ? IrisStyle.inkOnLight : IrisStyle.text)
        opacity: root.containsMouse || menu.active ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: IrisStyle.duration(120); easing.type: IrisStyle.feedbackEasing } }
    }
    readonly property color ink: root.light ? IrisStyle.inkOnLight : IrisStyle.text
    readonly property int logoSize: Math.round(root.face)
    // The swirl cut out of the text's colour: its own file is near white, unreadable on a light bar.
    Image {
        id: logoImage
        visible: false
        anchors.centerIn: parent
        width: root.logoSize
        height: root.logoSize
        source: root.debian ? "file://" + root.logo : ""
        sourceSize: Qt.size(root.logoSize * 2, root.logoSize * 2)
        fillMode: Image.PreserveAspectFit
        layer.enabled: root.debian
    }
    Rectangle {
        visible: root.debian
        anchors.fill: logoImage
        color: root.ink
        layer.enabled: root.debian
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: logoImage
            maskThresholdMin: 0.3
            maskSpreadAtMin: 0.4
        }
    }
    SmartAppIcon {
        visible: !root.debian
        anchors.centerIn: parent
        icon: "distributor-logo"
        fallback: "start-here"
        iconSize: root.logoSize
        monochrome: true
        color: root.ink
    }
    IrisDesktopMenu {
        id: menu
        anchorItem: root
        opensToward: root.vertical ? "right" : "down"
        openerClickable: true
    }
}
