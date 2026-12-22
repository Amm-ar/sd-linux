import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.settings

// Wi-Fi: on or off, the network in use, the Personal Hotspot, the networks around. A new secured one asks its password here.
Column {
    id: root
    spacing: 20
    property bool on: true
    property string current: ""
    property bool hotspot: false
    property bool hotspotKnown: false
    property var known: ({})  // a saved network's SSID: its profile's name
    property var networks: []
    property string asking: ""
    function fields(line: string): var {
        const out = [""]
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length) { out[out.length - 1] += line[++i]; continue }
            if (line[i] === ":") out.push(""); else out[out.length - 1] += line[i]
        }
        return out
    }
    function run(command: var): void { Quickshell.execDetached(command); again.restart() }
    Timer { id: again; interval: 2500; onTriggered: read.running = true }
    Timer { interval: 10000; running: true; repeat: true; onTriggered: read.running = true }
    Process {
        id: read
        running: true
        command: ["sh", "-c", "nmcli radio wifi; echo ---; nmcli -t -f TYPE,STATE,CONNECTION dev; echo ---; nmcli -t -f NAME,TYPE con show; echo ---; "
            + "nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan auto; echo ---; "
            + "nmcli -t -f NAME,TYPE con show | grep ':802-11-wireless$' | sed 's/:802-11-wireless$//' | while IFS= read -r n; do "
            + "printf '%s\\t%s\\n' \"$(nmcli -g 802-11-wireless.ssid con show \"$n\" 2>/dev/null)\" \"$n\"; done"]
        stdout: StdioCollector { onStreamFinished: {
            const p = text.split("---\n")
            root.on = p[0].trim() === "enabled"
            const wifi = (p[1] ?? "").trim().split("\n").map(l => root.fields(l)).find(d => d[0] === "wifi" && d[1] === "connected")
            root.hotspot = !!wifi && wifi[2] === "Hotspot"
            root.current = wifi && !root.hotspot ? wifi[2] : ""
            const cons = (p[2] ?? "").trim().split("\n").map(l => root.fields(l))
            root.hotspotKnown = cons.some(c => c[0] === "Hotspot")
            const known = {}
            for (const line of (p[4] ?? "").trim().split("\n")) {
                const tab = line.indexOf("\t")
                if (tab > 0 && !line.startsWith("Hotspot")) known[line.slice(0, tab).replace(/\\:/g, ":")] = line.slice(tab + 1).replace(/\\:/g, ":")
            }
            root.known = known
            const seen = {}
            root.networks = (p[3] ?? "").trim().split("\n").filter(l => l).map(l => root.fields(l))
                .map(f => ({ inUse: f[0] === "*", signal: Number(f[1]), secure: !!f[2] && f[2] !== "--", ssid: f[3] ?? "" }))
                .filter(n => n.ssid && !seen[n.ssid] && (seen[n.ssid] = true)).sort((a, b) => b.signal - a.signal)
        } }
    }
    Process {
        id: joiner
        property string secret: ""
        stdinEnabled: true
        onStarted: { write(secret + "\n"); secret = ""; stdinEnabled = false }
        onExited: { stdinEnabled = true; again.restart() }
    }
    Group {
        Field { label: "Wi-Fi"; detail: root.hotspot ? "Sharing the internet as a Personal Hotspot" : root.current ? "Connected to " + root.current : ""
            Switch { on: root.on; onToggled: v => root.run(["nmcli", "radio", "wifi", v ? "on" : "off"]) } }
        Field { label: "Personal Hotspot"; detail: "Share this computer's internet over Wi-Fi"
            Switch { on: root.hotspot; onToggled: v => root.run(root.hotspotKnown ? ["nmcli", "connection", v ? "up" : "down", "Hotspot"] : ["nmcli", "dev", "wifi", "hotspot"]) } }
    }
    Group {
        visible: root.on && !root.hotspot && root.networks.length > 0
        title: "Networks"
        Repeater {
            model: root.networks.slice(0, 14)
            delegate: Field {
                required property var modelData
                label: modelData.ssid
                detail: modelData.inUse ? "Connected" : root.known[modelData.ssid] !== undefined ? "Known network" : ""
                Item {
                    width: kids.width; height: 24
                    Row {
                        id: kids
                        spacing: 8
                        Symbol { visible: modelData.secure; anchors.verticalCenter: parent.verticalCenter; text: "lock"; size: 14; color: Theme.textSecondary }
                        Symbol { anchors.verticalCenter: parent.verticalCenter; text: "wifi"; size: 16; fill: 1; opacity: 0.35 + modelData.signal / 150 }
                        Button { visible: !modelData.inUse; text: "Connect"
                            onClicked: root.known[modelData.ssid] !== undefined ? root.run(["nmcli", "connection", "up", "id", root.known[modelData.ssid]])
                                : modelData.secure ? root.asking = modelData.ssid : root.run(["nmcli", "dev", "wifi", "connect", modelData.ssid]) }
                    }
                }
            }
        }
    }
    Group {
        visible: root.asking.length > 0
        title: "Join “" + root.asking + "”"
        Field {
            label: "Password"
            Rectangle {
                width: 220; height: 24; radius: 6; color: Theme.content; border.width: 1; border.color: Theme.accent
                TextInput { id: secret; anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password; color: Theme.text; font.family: Theme.font; font.pixelSize: 13
                    Keys.onReturnPressed: join.clicked(null) }
            }
        }
        Field { label: ""
            Row { spacing: 8
                Button { text: "Cancel"; onClicked: { root.asking = ""; secret.text = "" } }
                Button { id: join; text: "Join"; primary: true
                    onClicked: { joiner.command = [Quickshell.shellDir + "/bin/sd-wifi-join", root.asking]; joiner.secret = secret.text
                        joiner.running = true; secret.text = ""; root.asking = "" } } } }
    }
}
