import QtQuick
// One glyph of Material Symbols Rounded, the nearest free set to SF Symbols.
Text {
    property real size: 16
    property real fill: 0
    font.family: Theme.symbols
    font.pixelSize: size
    font.variableAxes: ({ "FILL": fill, "wght": 400, "opsz": 20 })
    color: Theme.text
    renderType: Text.NativeRendering
}
