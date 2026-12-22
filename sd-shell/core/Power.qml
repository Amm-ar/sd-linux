pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Battery care and the fan, through the root helpers polkit lets the session run without a password:
// /usr/local/libexec/inir-battery-thresholds START STOP and inir-power-limits fan auto|quiet.
Singleton {
    id: root
    readonly property string thresholds: "/usr/local/libexec/inir-battery-thresholds"
    readonly property string limits: "/usr/local/libexec/inir-power-limits"
    property int chargeStop: 100
    property bool lowPower: false
    property int cpuTemp: 0
    property int fanRpm: 0
    // Quiet fan: level 2, renewed every minute (the firmware's watchdog brings it back to auto by itself if this stops);
    // over 75 °C it goes back to auto until 65 °C.
    readonly property bool fanQuiet: Settings.data.fanQuiet
    property bool fanHot: false

    function setChargeLimit(stop: int): void {
        Quickshell.execDetached(["pkexec", root.thresholds, String(stop - 5), String(stop)])
        root.chargeStop = stop
    }
    function setLowPower(on: bool): void {
        Quickshell.execDetached(["powerprofilesctl", "set", on ? "power-saver" : "balanced"])
        root.lowPower = on
    }
    function setFanQuiet(on: bool): void { Settings.data.fanQuiet = on; root.applyFan() }
    function applyFan(): void {
        Quickshell.execDetached(["pkexec", root.limits, "fan", root.fanQuiet && !root.fanHot ? "quiet" : "auto"])
    }

    Process {
        id: read
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT0/charge_control_end_threshold 2>/dev/null || echo 100; "
            + "powerprofilesctl get 2>/dev/null || echo balanced; "
            + "for h in /sys/class/hwmon/hwmon*; do [ \"$(cat $h/name)\" = coretemp ] && cat $h/temp1_input && break; done; "
            + "sed -n 's/^speed:[[:space:]]*//p' /proc/acpi/ibm/fan 2>/dev/null || echo 0"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.trim().split("\n")
            root.chargeStop = Number(l[0]) || 100
            root.lowPower = l[1] === "power-saver"
            root.cpuTemp = Math.round(Number(l[2] ?? 0) / 1000)
            root.fanRpm = Number(l[3] ?? 0)
            if (root.fanQuiet && !root.fanHot && root.cpuTemp > 75) { root.fanHot = true; root.applyFan() }
            else if (root.fanHot && root.cpuTemp < 65) { root.fanHot = false; root.applyFan() }
        } }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: read.running = true }
    Timer { interval: 60000; running: root.fanQuiet && !root.fanHot; repeat: true; triggeredOnStart: true; onTriggered: root.applyFan() }
}
