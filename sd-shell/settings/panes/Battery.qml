import QtQuick
import Quickshell.Services.UPower
import qs.core
import qs.settings

// Battery: Low Power Mode, how full it charges, the quiet fan, and how the battery is doing.
Column {
    id: root
    spacing: 20
    readonly property var battery: UPower.displayDevice
    Group {
        Field { label: "Low Power Mode"; detail: "Saves energy by slowing the processor and dimming less often"
            Switch { on: Power.lowPower; onToggled: v => Power.setLowPower(v) } }
        Field { label: "Charge limit"; detail: "Stopping short of full keeps the battery healthy longer"
            Choice { choices: [80, 85, 90, 95, 100].map(v => ({ label: v + "%", value: v }))
                value: Power.chargeStop; onChosen: v => Power.setChargeLimit(v) } }
        Field { label: "Quiet fan"; detail: "Keeps the fan low; it speeds up by itself over 75 °C"
            Switch { on: Power.fanQuiet; onToggled: v => Power.setFanQuiet(v) } }
        Field { label: "Show percentage in the menu bar"
            Switch { on: Settings.data.batteryPercent; onToggled: v => Settings.data.batteryPercent = v } }
    }
    Group {
        title: "Battery Health"
        Field { label: "Charge"; Value { text: Math.round((root.battery?.percentage ?? 0) * 100) + "%" } }
        Field { label: "Maximum capacity"; Value { text: (root.battery?.healthPercentage ?? 0) > 0
            ? Math.round(root.battery.healthPercentage) + "%" : "—" } }
        Field { label: "Processor"; Value { text: Power.cpuTemp + " °C · fan " + (Power.fanRpm > 0 ? Power.fanRpm + " rpm" : "off") } }
    }
}
