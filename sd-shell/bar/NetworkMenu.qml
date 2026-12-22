import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core

// The Wi-Fi menu, as a Mac's: Wi-Fi on or off, the Personal Hotspot, known and other networks, mobile data, and the
// network settings. A new secured network asks for its password in a small dialog.
Scope {
    id: root
    property Item opener
    property bool shown: false
    property bool wifiOn: true
    property bool hotspotOn: false
    property bool hotspotKnown: false
    property var known: ({})    // a saved Wi-Fi network's SSID: its profile's name
    property var networks: []   // { ssid, signal, secure, inUse }
    property string cellName: ""
    property bool cellOn: false
    property string asking: ""  // the network whose password is asked
    property bool loaded: false  // opened once the lists are in: a popup does not grow after it shows

    // nmcli's terse fields are split on colons it did not escape.
    function fields(line: string): var {
        const out = [""]
        for (let i = 0; i < line.length; i++) {
            if (line[i] === "\\" && i + 1 < line.length) { out[out.length - 1] += line[++i]; continue }
            if (line[i] === ":") out.push(""); else out[out.length - 1] += line[i]
        }
        return out
    }
    function refresh(): void { read.running = true }
    function run(command: var): void { Quickshell.execDetached(command); later.restart() }
    Timer { id: later; interval: 2500; onTriggered: root.refresh() }

    Process {
        id: read
        command: ["sh", "-c", "nmcli radio wifi; echo ---; nmcli -t -f TYPE,STATE,CONNECTION dev; echo ---; "
            + "nmcli -t -f NAME,TYPE con show; echo ---; nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan auto; echo ---; "
            + "nmcli -t -f NAME,TYPE con show | grep ':802-11-wireless$' | sed 's/:802-11-wireless$//' | while IFS= read -r n; do "
            + "printf '%s\\t%s\\n' \"$(nmcli -g 802-11-wireless.ssid con show \"$n\" 2>/dev/null)\" \"$n\"; done"]
        stdout: StdioCollector { onStreamFinished: {
            root.loaded = true
            const parts = text.split("---\n")
            root.wifiOn = parts[0].trim() === "enabled"
            const devs = (parts[1] ?? "").trim().split("\n").map(l => root.fields(l))
            const wifi = devs.find(d => d[0] === "wifi" && d[1] === "connected")
            root.hotspotOn = !!wifi && wifi[2] === "Hotspot"
            const cell = devs.find(d => d[0] === "gsm")
            root.cellOn = !!cell && cell[1] === "connected"
            root.cellName = cell ? (cell[2] || "Mobile Data") : ""
            const cons = (parts[2] ?? "").trim().split("\n").map(l => root.fields(l))
            root.hotspotKnown = cons.some(c => c[0] === "Hotspot")
            // Saved networks by their SSID (a profile's name may differ from it); nmcli -t escapes ':' in names, so unescape.
            const known = {}
            for (const line of (parts[4] ?? "").trim().split("\n")) {
                const tab = line.indexOf("\t")
                if (tab > 0 && !line.startsWith("Hotspot")) known[line.slice(0, tab).replace(/\\:/g, ":")] = line.slice(tab + 1).replace(/\\:/g, ":")
            }
            root.known = known
            const seen = {}
            root.networks = (parts[3] ?? "").trim().split("\n").filter(l => l.length > 0).map(l => root.fields(l))
                .map(f => ({ inUse: f[0] === "*", signal: Number(f[1]), secure: (f[2] ?? "").length > 0 && f[2] !== "--", ssid: f[3] ?? "" }))
                .filter(n => n.ssid.length > 0 && !seen[n.ssid] && (seen[n.ssid] = true))
                .sort((a, b) => b.signal - a.signal)
        } }
    }
    onShownChanged: { root.loaded = false; if (shown) refresh(); else menu.visible = false }
    onLoadedChanged: if (root.loaded && root.shown) menu.visible = true

    Menu {
        id: menu
        opener: root.opener
        // Shown once the lists are in (a popup does not grow after it shows), set imperatively: a click on a row hides it.
        onVisibleChanged: if (!visible) root.shown = false
        rows: {
            const rows = [{ text: "Wi-Fi", checked: root.wifiOn,
                action: () => root.run(["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"]) }]
            rows.push({ separator: true }, { header: "Personal Hotspot" }, root.hotspotKnown
                ? { text: "Personal Hotspot", checked: root.hotspotOn, action: () => root.run(["nmcli", "connection", root.hotspotOn ? "down" : "up", "Hotspot"]) }
                : { text: "Turn On Personal Hotspot", action: () => root.run(["nmcli", "dev", "wifi", "hotspot"]) })
            if (root.wifiOn && !root.hotspotOn) {
                const mine = root.networks.filter(n => root.known[n.ssid] !== undefined)
                const other = root.networks.filter(n => root.known[n.ssid] === undefined).slice(0, 8)
                const row = n => ({ text: n.ssid + (n.secure ? "  🔒" : ""), checked: n.inUse,
                    action: () => root.known[n.ssid] !== undefined ? root.run(["nmcli", "connection", "up", "id", root.known[n.ssid]])
                        : n.secure ? root.asking = n.ssid : root.run(["nmcli", "dev", "wifi", "connect", n.ssid]) })
                if (mine.length > 0) rows.push({ separator: true }, { header: "Known Networks" }, ...mine.map(row))
                if (other.length > 0) rows.push({ separator: true }, { header: "Other Networks" }, ...other.map(row))
            }
            if (root.cellName) rows.push({ separator: true }, { header: "Mobile Data" },
                { text: root.cellName, checked: root.cellOn, action: () => root.run(["nmcli", "radio", "wwan", root.cellOn ? "off" : "on"]) })
            rows.push({ separator: true }, { text: "Network Settings…", action: () => Quickshell.execDetached(["nm-connection-editor"]) })
            return rows
        }
    }

    // The password goes to the joiner's stdin, never onto a command line.
    Process {
        id: joiner
        property string secret: ""
        stdinEnabled: true
        onStarted: { write(secret + "\n"); secret = ""; stdinEnabled = false }
        onExited: { stdinEnabled = true; later.restart() }
    }
    // The password of a new network, asked as a Mac asks it
    PanelWindow {
        visible: root.asking.length > 0
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "sd-shell:wifi-password"
        WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        onVisibleChanged: if (visible) { secret.text = ""; secret.forceActiveFocus() }
        Rectangle { anchors.fill: parent; color: "#33000000" }
        Rectangle {
            anchors.centerIn: parent
            width: 320; height: 168; radius: 14
            color: Theme.popover; border.width: 1; border.color: Theme.hairline
            Column {
                anchors { fill: parent; margins: 18 }
                spacing: 10
                Text { width: parent.width; wrapMode: Text.Wrap; text: "The Wi-Fi network “" + root.asking + "” requires a password."
                    color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize; font.weight: Font.Bold }
                Rectangle {
                    width: parent.width; height: 26; radius: 6
                    color: Theme.grouped; border.width: 2; border.color: Theme.accent
                    TextInput {
                        id: secret
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize
                        Keys.onReturnPressed: join.clicked(null)
                        Keys.onEscapePressed: root.asking = ""
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    MouseArea { width: 80; height: 26; onClicked: root.asking = ""
                        Rectangle { anchors.fill: parent; radius: 6; color: Theme.grouped; border.width: 1; border.color: Theme.hairline }
                        Text { anchors.centerIn: parent; text: "Cancel"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.textSize } }
                    MouseArea { id: join; width: 80; height: 26
                        onClicked: { joiner.command = [Quickshell.shellDir + "/bin/sd-wifi-join", root.asking]; joiner.secret = secret.text
                            joiner.running = true; root.asking = ""; secret.text = "" }
                        Rectangle { anchors.fill: parent; radius: 6; color: Theme.accent }
                        Text { anchors.centerIn: parent; text: "Join"; color: "#ffffff"; font.family: Theme.font; font.pixelSize: Theme.textSize; font.weight: Font.DemiBold } }
                }
            }
        }
    }
}
