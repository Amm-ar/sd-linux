import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.core
import qs.settings

// Bluetooth: on or off, your devices (connect, disconnect, forget) and, while this page is open, the ones nearby.
Column {
    id: root
    spacing: 20
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: Array.from(root.adapter?.devices?.values ?? [])
    Component.onCompleted: if (root.adapter?.enabled) root.adapter.discovering = true
    Component.onDestruction: if (root.adapter) root.adapter.discovering = false
    Group {
        Field { label: "Bluetooth"; detail: root.adapter ? "This computer is discoverable as “" + (root.adapter.name || Account.host) + "”" : "No Bluetooth here"
            Switch { on: root.adapter?.enabled ?? false; onToggled: v => { if (root.adapter) { root.adapter.enabled = v; root.adapter.discovering = v } } } }
    }
    Group {
        visible: root.devices.some(d => d.paired)
        title: "My Devices"
        Repeater {
            model: root.devices.filter(d => d.paired)
            delegate: Field {
                required property var modelData
                label: modelData.name || modelData.address
                detail: modelData.connected ? "Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "") : "Not Connected"
                Row { spacing: 8
                    Button { text: modelData.connected ? "Disconnect" : "Connect"; onClicked: modelData.connected ? modelData.disconnect() : modelData.connect() }
                    Button { text: "Forget"; onClicked: modelData.forget() } }
            }
        }
    }
    Group {
        visible: (root.adapter?.enabled ?? false) && root.devices.some(d => !d.paired)
        title: "Nearby Devices"
        Repeater {
            model: root.devices.filter(d => !d.paired && d.name)
            delegate: Field {
                required property var modelData
                label: modelData.name
                Button { text: modelData.pairing ? "Connecting…" : "Connect"; onClicked: modelData.pair() }
            }
        }
    }
}
