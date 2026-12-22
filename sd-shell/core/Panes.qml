pragma Singleton
import QtQuick
import Quickshell

// System Settings' panes, in macOS's order and colours: the sidebar lists them, Spotlight finds them.
Singleton {
    readonly property var list: [
        { id: "wifi", group: 0, title: "Wi-Fi", glyph: "wifi", tint: "#0a84ff", words: ["network", "internet", "hotspot", "wireless"] },
        { id: "bluetooth", group: 0, title: "Bluetooth", glyph: "bluetooth", tint: "#0a84ff", words: ["devices", "headphones", "pair"] },
        { id: "network", group: 0, title: "Network", glyph: "language", tint: "#0a84ff", words: ["mobile", "cellular", "sim", "modem", "sms", "ethernet", "vpn"] },
        { id: "notifications", group: 1, title: "Notifications", glyph: "notifications", tint: "#ff3b30", words: ["banners", "alerts", "do not disturb", "focus"] },
        { id: "sound", group: 1, title: "Sound", glyph: "volume_up", tint: "#ff2d55", words: ["volume", "speaker", "microphone", "output", "input", "audio"] },
        { id: "general", group: 2, title: "General", glyph: "settings", tint: "#8e8e93", words: ["about", "storage", "software", "computer", "date", "time", "login"] },
        { id: "appearance", group: 2, title: "Appearance", glyph: "contrast", tint: "#1c1c1e", words: ["dark", "light", "mode", "theme", "accent"] },
        { id: "desktop", group: 2, title: "Desktop & Dock", glyph: "dock_to_bottom", tint: "#1c1c1e", words: ["dock", "icons", "size", "desktop", "stage"] },
        { id: "displays", group: 2, title: "Displays", glyph: "desktop_windows", tint: "#0a84ff", words: ["brightness", "scale", "resolution", "night"] },
        { id: "wallpaper", group: 2, title: "Wallpaper", glyph: "wallpaper", tint: "#32ade6", words: ["background", "picture"] },
        { id: "battery", group: 3, title: "Battery", glyph: "battery_full", tint: "#34c759", words: ["power", "charge", "low power", "fan", "energy"] },
        { id: "lock", group: 4, title: "Lock Screen", glyph: "lock", tint: "#1c1c1e", words: ["screen saver", "idle", "sleep", "password", "touch id"] },
        { id: "users", group: 4, title: "Users & Groups", glyph: "group", tint: "#8e8e93", words: ["account", "name", "picture", "avatar"] },
        { id: "keyboard", group: 5, title: "Keyboard", glyph: "keyboard", tint: "#8e8e93", words: ["layout", "input", "repeat", "shortcuts", "arabic"] },
        { id: "trackpad", group: 5, title: "Trackpad", glyph: "touch_app", tint: "#8e8e93", words: ["tap", "click", "scroll", "natural", "mouse", "gestures"] }
    ]
}
