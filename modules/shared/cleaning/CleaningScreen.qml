pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Black while the laptop is wiped: dust and marks show, and nothing on it looks like it could be pressed.
Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: win.modelData
        color: "black"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "inir:cleaning"
        WlrLayershell.layer: WlrLayer.Overlay

        Column {
            anchors.centerIn: parent
            spacing: 14
            MaterialSymbol {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "cleaning_services"
                iconSize: 44
                color: "#9aa0a6"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: `${Math.floor(CleaningMode.left / 60)}:${String(CleaningMode.left % 60).padStart(2, "0")}`
                color: "white"
                font { family: Appearance.font.family.title; pixelSize: 88; weight: Font.DemiBold; features: ({ "tnum": 1 }) }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Translation.tr("Keyboard, touchpad and touchscreen are off")
                color: "#e8eaed"
                font { family: Appearance.font.family.main; pixelSize: 18 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: CleaningMode.holdLeft > 0 ? Translation.tr("Keep holding… %1").arg(CleaningMode.holdLeft)
                    : Translation.tr("Hold both Ctrl keys for 3 seconds to finish early. The power button still works.")
                color: "#9aa0a6"
                font { family: Appearance.font.family.main; pixelSize: 14 }
            }
        }
    }
}
