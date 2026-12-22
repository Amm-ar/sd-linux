import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.settings

// General: About this computer, its storage, and the date and time.
Column {
    id: root
    spacing: 20
    property var about: ({})
    Process {
        running: true
        command: ["sh", "-c", "cat /sys/class/dmi/id/product_version 2>/dev/null || cat /sys/class/dmi/id/product_name; "
            + "lscpu | sed -n 's/^Model name:[[:space:]]*//p'; free -h --si | awk '/^Mem:/{print $2}'; "
            + ". /etc/os-release; echo \"$PRETTY_NAME\"; uname -r; df -h --output=used,size / | tail -1; uptime -p"]
        stdout: StdioCollector { onStreamFinished: {
            const l = text.split("\n")
            const disk = (l[5] ?? "").trim().split(/\s+/)
            root.about = { model: l[0], cpu: l[1], memory: l[2], os: l[3], kernel: l[4], used: disk[0], size: disk[1], up: (l[6] ?? "").replace(/^up /, "") }
        } }
    }
    Column {
        width: parent.width
        spacing: 6
        Symbol { anchors.horizontalCenter: parent.horizontalCenter; text: "laptop_mac"; size: 64; color: Theme.textSecondary }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.about.model || "Computer"; color: Theme.text
            font.family: Theme.font; font.pixelSize: 20; font.weight: Font.Bold }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.about.os ?? ""; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: 12 }
    }
    Group {
        title: "About"
        Field { label: "Name"; Value { text: Account.host } }
        Field { label: "Processor"; Value { text: root.about.cpu ?? "" } }
        Field { label: "Memory"; Value { text: root.about.memory ?? "" } }
        Field { label: "Operating System"; Value { text: (root.about.os ?? "") + " · sd-linux" } }
        Field { label: "Kernel"; Value { text: root.about.kernel ?? "" } }
        Field { label: "Up"; Value { text: root.about.up ?? "" } }
    }
    Group {
        title: "Storage"
        Field { label: "Startup Disk"; detail: "/"; Value { text: root.about.used ? root.about.used + " of " + root.about.size + " used" : "" } }
    }
    Group {
        title: "Date & Time"
        Field { label: "24-hour time"; Switch { on: Settings.data.clock24; onToggled: v => Settings.data.clock24 = v } }
    }
}
