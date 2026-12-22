pragma Singleton
import QtQuick
import Quickshell

// Apple's system colours for light and dark (macOS Sonoma, before Liquid Glass), Inter for SF, and the sizes the Mac uses.
Singleton {
    id: root
    readonly property bool dark: {
        const s = Settings.data.scheme
        if (s === "auto") { const h = clock.date.getHours(); return h < 7 || h >= 19 }
        return s === "dark"
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Surfaces
    readonly property color window: dark ? "#1e1e1e" : "#ececec"
    readonly property color menuBar: dark ? "#262626" : "#f2f2f2"
    readonly property color popover: dark ? "#2c2c2e" : "#f6f6f6"
    readonly property color grouped: dark ? "#2c2c2e" : "#ffffff"
    readonly property color sidebar: dark ? "#262628" : "#e8e8ea"
    readonly property color content: dark ? "#1e1e1e" : "#f2f2f4"
    readonly property color dock: dark ? "#2c2c2ef2" : "#f6f6f6f2"
    readonly property color hairline: dark ? "#3a3a3c" : "#d1d1d6"
    readonly property color hover: dark ? "#ffffff1f" : "#0000000f"
    // Ink
    readonly property color text: dark ? "#f5f5f7" : "#1d1d1f"
    readonly property color textSecondary: dark ? "#a1a1a6" : "#6e6e73"
    readonly property color textTertiary: dark ? "#6e6e73" : "#a1a1a6"
    // System colours
    // The accent macOS lets you choose in Appearance, in its light and dark tones.
    readonly property var accents: ({
        blue: ["#007aff", "#0a84ff"], purple: ["#953d96", "#a550a7"], pink: ["#e0408a", "#f74f9e"], red: ["#e0383e", "#ff5257"],
        orange: ["#f7821b", "#f7821b"], yellow: ["#ffc600", "#ffc600"], green: ["#62ba46", "#62ba46"], graphite: ["#8c8c8c", "#8c8c8c"] })
    readonly property color accent: (root.accents[Settings.data.accent] ?? root.accents.blue)[dark ? 1 : 0]
    readonly property color green: dark ? "#30d158" : "#28cd41"
    readonly property color orange: dark ? "#ff9f0a" : "#ff9500"
    readonly property color red: dark ? "#ff453a" : "#ff3b30"
    readonly property color yellow: dark ? "#ffd60a" : "#ffcc00"

    readonly property string font: "Inter"
    readonly property string mono: "JetBrains Mono"
    readonly property string symbols: "Material Symbols Rounded"
    readonly property int textSize: 13
    readonly property int smallSize: 11
    readonly property int menuBarHeight: 24
    readonly property int radius: 10
}
