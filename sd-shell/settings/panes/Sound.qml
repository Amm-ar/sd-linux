import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.core
import qs.settings

// Sound: where it plays and how loud, the microphone and how much it hears.
Column {
    id: root
    spacing: 20
    readonly property var nodes: Array.from(Pipewire.nodes.values ?? []).filter(n => n.audio && !n.isStream)
    readonly property var outputs: root.nodes.filter(n => n.isSink)
    readonly property var inputs: root.nodes.filter(n => !n.isSink)
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source].concat(root.nodes) }
    Group {
        title: "Output"
        Field { label: "Output volume"
            Row { spacing: 10
                Slider { anchors.verticalCenter: parent.verticalCenter; value: root.sink?.audio?.volume ?? 0
                    onMoved: v => { if (root.sink?.audio) { root.sink.audio.muted = false; root.sink.audio.volume = v } } }
                Switch { anchors.verticalCenter: parent.verticalCenter; on: !(root.sink?.audio?.muted ?? true)
                    onToggled: v => { if (root.sink?.audio) root.sink.audio.muted = !v } } } }
        Repeater {
            model: root.outputs
            delegate: Field {
                required property var modelData
                label: modelData.description || modelData.nickname || modelData.name
                Button { text: Pipewire.defaultAudioSink === modelData ? "In Use" : "Use"; primary: Pipewire.defaultAudioSink === modelData
                    onClicked: Pipewire.preferredDefaultAudioSink = modelData }
            }
        }
    }
    Group {
        title: "Input"
        Field { label: "Input volume"
            Slider { value: root.source?.audio?.volume ?? 0; onMoved: v => { if (root.source?.audio) root.source.audio.volume = v } } }
        Repeater {
            model: root.inputs
            delegate: Field {
                required property var modelData
                label: modelData.description || modelData.nickname || modelData.name
                Button { text: Pipewire.defaultAudioSource === modelData ? "In Use" : "Use"; primary: Pipewire.defaultAudioSource === modelData
                    onClicked: Pipewire.preferredDefaultAudioSource = modelData }
            }
        }
    }
}
