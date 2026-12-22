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

    // Labelled readings, one per line: a machine without coretemp or a ThinkPad fan just lacks that line.
    property bool fanControl: false
    Process {
        id: read
        command: ["sh", "-c", "echo stop=$(cat /sys/class/power_supply/BAT0/charge_control_end_threshold 2>/dev/null); "
            + "echo profile=$(powerprofilesctl get 2>/dev/null); "
            + "for h in /sys/class/hwmon/hwmon*; do case \"$(cat $h/name)\" in coretemp|k10temp|zenpower) echo temp=$(cat $h/temp1_input); break;; esac; done; "
            + "[ -w /proc/acpi/ibm/fan ] || grep -q '^commands:' /proc/acpi/ibm/fan 2>/dev/null && echo fanctl=1; "
            + "echo rpm=$(sed -n 's/^speed:[[:space:]]*//p' /proc/acpi/ibm/fan 2>/dev/null)"]
        stdout: StdioCollector { onStreamFinished: {
            const v = {}
            for (const line of text.split("\n")) { const i = line.indexOf("="); if (i > 0) v[line.slice(0, i)] = line.slice(i + 1) }
            root.chargeStop = Number(v.stop) || 100
            root.lowPower = v.profile === "power-saver"
            root.cpuTemp = Math.round(Number(v.temp || 0) / 1000)
            root.fanRpm = Number(v.rpm) || 0
            root.fanControl = v.fanctl === "1"
            if (!root.fanControl) return
            if (root.fanQuiet && !root.fanHot && root.cpuTemp > 75) { root.fanHot = true; root.applyFan() }
            else if (root.fanHot && root.cpuTemp < 65) { root.fanHot = false; root.applyFan() }
        } }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: read.running = true }
    Timer { interval: 60000; running: root.fanControl && root.fanQuiet && !root.fanHot; repeat: true; triggeredOnStart: true; onTriggered: root.applyFan() }
}
