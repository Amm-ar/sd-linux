pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.iris.style

// Where charging starts and stops: a slider with both, and the pairs worth starting from.
ColumnLayout {
    id: root

    readonly property real d: IrisStyle.density
    readonly property var hints: ({
        lifespan: Translation.tr("Longest battery life, for mostly plugged in"),
        balanced: Translation.tr("Good for every day"),
        often: Translation.tr("More hours, still easier on the battery"),
        full: Translation.tr("Everything it holds, for a day away")
    })
    readonly property string near: Object.keys(BatteryCare.presets).find(name => {
        const pair = BatteryCare.presets[name]
        return pair.stop === slider.shownHigh && (slider.single || pair.start === slider.shownLow)
    }) ?? ""
    spacing: Math.round(5 * root.d)

    RowLayout {
        Layout.fillWidth: true
        IrisText {
            text: Translation.tr("Charging")
            color: IrisStyle.textSecondary
            font.pixelSize: IrisStyle.typeMeta
            font.weight: IrisStyle.weight(Font.Medium)
        }
        IrisText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: BatteryCare.fullOnceActive && !slider.held ? Translation.tr("To 100% this once")
                : slider.single ? Translation.tr("Stops at %1%").arg(slider.shownHigh)
                : Translation.tr("Starts below %1% · stops at %2%").arg(slider.shownLow).arg(slider.shownHigh)
            elide: Text.ElideRight
            color: IrisStyle.textSecondary
            font.pixelSize: IrisStyle.typeFootnote
            font.features: ({ "tnum": 1 })
        }
    }
    IrisRangeSlider {
        id: slider
        Layout.fillWidth: true
        accessibleName: Translation.tr("Charging")
        from: 20
        to: 100
        single: !BatteryCare.startSupported
        low: Math.max(20, BatteryCare.startThreshold)
        high: BatteryCare.stopThreshold
        marks: Object.values(BatteryCare.presets).map(pair => pair.stop).filter(stop => stop < 100)
        onPicked: (low, high) => BatteryCare.setAndRemember(low, high)
    }
    IrisSegmented {
        Layout.fillWidth: true
        implicitHeight: Math.round(30 * root.d)
        accessibleName: Translation.tr("Suggested")
        options: Object.keys(BatteryCare.presets).map(name => ({ value: name, label: BatteryCare.presets[name].stop + "%" }))
        current: BatteryCare.fullOnceActive ? "" : root.near
        onPicked: value => BatteryCare.applyPreset(value)
    }
    IrisText {
        Layout.fillWidth: true
        text: root.hints[root.near] ?? Translation.tr("Your own. Suggested for every day: 75–80%")
        wrapMode: Text.WordWrap
        color: IrisStyle.textTertiary
        font.pixelSize: IrisStyle.typeFootnote
    }
}
