import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.settings

// Network: mobile data (the SIM, the carrier, the signal), its text messages, and wired connections.
Column {
    id: root
    spacing: 20
    property var modem: ({})
    property var messages: []
    property bool cellOn: false
    Process {
        id: read
        running: true
        command: ["sh", "-c", "nmcli radio wwan; mmcli -m any -K 2>/dev/null | grep -E 'modem.3gpp.operator-name|modem.generic.signal-quality.value|access-technologies.value\\[1\\]|modem.generic.state |modem.generic.own-numbers.value\\[1\\]'; "
            + "echo ---; for s in $(mmcli -m any --messaging-list-sms 2>/dev/null | grep -o '/SMS/[0-9]*' | head -n 20); do "
            + "mmcli -s \"${s##*/}\" -K 2>/dev/null | grep -E 'sms.content.(number|text)|sms.properties.timestamp' | tr '\\n' '\\037'; echo; done"]
        stdout: StdioCollector { onStreamFinished: {
            const parts = text.split("---\n")
            const lines = parts[0].trim().split("\n")
            root.cellOn = lines[0] === "enabled"
            const m = {}
            for (const l of lines.slice(1)) { const i = l.indexOf(":"); if (i > 0) m[l.slice(0, i).trim()] = l.slice(i + 1).trim() }
            root.modem = m
            root.messages = (parts[1] ?? "").split("\n").filter(l => l).map(l => {
                const f = {}
                for (const kv of l.split("\x1f")) { const i = kv.indexOf(":"); if (i > 0) f[kv.slice(0, i).trim()] = kv.slice(i + 1).trim() }
                return { from: f["sms.content.number"] ?? "", text: f["sms.content.text"] ?? "", when: f["sms.properties.timestamp"] ?? "" }
            }).sort((a, b) => b.when.localeCompare(a.when))
        } }
    }
    readonly property string carrier: root.modem["modem.3gpp.operator-name"] ?? ""
    Group {
        title: "Mobile Data"
        Field { label: "Mobile Data"; detail: root.carrier ? root.carrier + " · " + (root.modem["modem.generic.access-technologies.value[1]"] ?? "").toUpperCase()
                + " · " + (root.modem["modem.generic.signal-quality.value"] ?? "?") + "% signal" : "No SIM or modem"
            Switch { on: root.cellOn; onToggled: v => { Quickshell.execDetached(["nmcli", "radio", "wwan", v ? "on" : "off"]); root.cellOn = v } } }
        Field { visible: !!root.modem["modem.generic.own-numbers.value[1]"]; label: "My Number"; Value { text: root.modem["modem.generic.own-numbers.value[1]"] ?? "" } }
        Field { label: "Network Settings"; Button { text: "Open…"; onClicked: Quickshell.execDetached(["nm-connection-editor"]) } }
    }
    Group {
        visible: root.carrier.length > 0
        title: "Messages"
        footer: root.messages.length === 0 ? "No text messages on the SIM." : ""
        Repeater {
            model: root.messages
            delegate: Field {
                required property var modelData
                label: modelData.from
                detail: modelData.text
                Value { text: modelData.when.slice(0, 16).replace("T", " ") }
            }
        }
    }
}
