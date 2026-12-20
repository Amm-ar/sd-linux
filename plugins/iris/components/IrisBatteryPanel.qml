pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.modules.common
import qs.modules.iris.style

// The battery's own card: how hard the machine runs, what it saves on battery, how far it charges and the fan. The
// rest of it is in Battery care (Mod+B).
ColumnLayout {
    id: root

    readonly property real d: IrisStyle.density
    property real rowRadius: IrisStyle.radiusTile
    readonly property var saver: Config.options?.battery?.saver
    spacing: Math.round(10 * root.d)

    Component.onCompleted: { BatteryCare.refresh(); Thermals.watchers++ }
    Component.onDestruction: Thermals.watchers--

    component Choices: ColumnLayout {
        id: choices
        property string title: ""
        property string note: ""
        property alias options: segments.options
        property alias current: segments.current
        signal picked(var value)
        Layout.fillWidth: true
        spacing: Math.round(5 * root.d)
        RowLayout {
            Layout.fillWidth: true
            IrisText {
                text: choices.title
                color: IrisStyle.textSecondary
                font.pixelSize: IrisStyle.typeMeta
                font.weight: IrisStyle.weight(Font.Medium)
            }
            IrisText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: choices.note
                elide: Text.ElideRight
                color: IrisStyle.textTertiary
                font.pixelSize: IrisStyle.typeFootnote
                font.features: ({ "tnum": 1 })
            }
        }
        IrisSegmented {
            id: segments
            Layout.fillWidth: true
            implicitHeight: Math.round(32 * root.d)
            accessibleName: choices.title
            onPicked: value => choices.picked(value)
        }
    }

    Choices {
        visible: PowerProfilePersistence.available
        title: Translation.tr("Performance")
        options: [{ value: PowerProfile.PowerSaver, label: Translation.tr("Saver") }, { value: PowerProfile.Balanced, label: Translation.tr("Balanced") }]
            .concat(PowerProfilePersistence.available && PowerProfiles.hasPerformanceProfile ? [{ value: PowerProfile.Performance, label: Translation.tr("Performance") }] : [])
        current: PowerProfilePersistence.available ? PowerProfiles.profile : PowerProfile.Balanced
        onPicked: value => PowerProfiles.profile = value
    }
    IrisControlRow {
        Layout.leftMargin: -6 * root.d
        Layout.rightMargin: -6 * root.d
        plateRadius: root.rowRadius
        glyph: "energy_savings_leaf"
        label: Translation.tr("Battery saver")
        detail: !PowerSaver.enabled ? Translation.tr("Off") : PowerSaver.active ? Translation.tr("Saving now") : Translation.tr("Starts when you unplug")
        on: PowerSaver.enabled
        tint: IrisStyle.identity.green
        onToggled: Config.setNestedValue("battery.saver.enable", !PowerSaver.enabled)
    }
    Choices {
        visible: PowerSaver.enabled && PowerSaver.helperInstalled && /cpu=/.test(PowerSaver.limits)
        title: Translation.tr("CPU speed while saving")
        options: [{ value: 0, label: Translation.tr("No cap") }, { value: 2000, label: "2.0 GHz" }, { value: 1600, label: "1.6 GHz" }, { value: 1200, label: "1.2 GHz" }]
        current: root.saver?.cpuMaxMhz ?? 0
        onPicked: value => Config.setNestedValue("battery.saver.cpuMaxMhz", value)
    }
    Choices {
        visible: BatteryCare.thresholdsSupported
        title: Translation.tr("Charge up to")
        note: BatteryCare.fullOnceActive ? Translation.tr("100% this once") : segmentsKnown ? "" : Translation.tr("%1% now").arg(BatteryCare.stopThreshold)
        readonly property bool segmentsKnown: ["lifespan", "balanced", "full"].includes(BatteryCare.preset)
        options: [{ value: "lifespan", label: "60%" }, { value: "balanced", label: "80%" }, { value: "full", label: "100%" }]
        current: BatteryCare.fullOnceActive ? "" : BatteryCare.preset
        onPicked: value => BatteryCare.applyPreset(value)
    }
    Choices {
        visible: Thermals.fanAvailable
        title: Translation.tr("Fan")
        note: (Thermals.hot && Thermals.mode !== "auto" ? Translation.tr("auto while hot") + " · " : "") + `${Math.round(Thermals.cpuC)}°C` + (Thermals.fanRpm >= 0 ? " · " + Translation.tr("%1 rpm").arg(Thermals.fanRpm) : "")
        options: [{ value: "auto", label: Translation.tr("Auto") }, { value: "quiet", label: Translation.tr("Quiet") }, { value: "off", label: Translation.tr("Off") }]
            .filter(option => Array.from(Thermals.modes).includes(option.value))
        current: Thermals.mode
        onPicked: value => Config.setNestedValue("thermals.fan", value)
    }
}
