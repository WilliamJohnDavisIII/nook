import QtQuick

// Written by hand, in ballpoint.
Text {
    property real unit: 1
    property real size: 30
    property RoomLight light
    // Which pen: the blue one, the brown, or the red.
    property string pen: "blue"
    readonly property real dim: light ? Math.min(1, Math.max(0.42, light.on(872).y)) : 1
    color: pen === "red" ? Qt.rgba(0.61 * dim, 0.18 * dim, 0.13 * dim, 1) : pen === "brown" ? Qt.rgba(0.40 * dim, 0.28 * dim, 0.18 * dim, 1) : Qt.rgba(0.165 * dim, 0.19 * dim, 0.285 * dim, 1)
    font.family: hand.name
    font.pixelSize: Math.max(1, Math.round(size * unit))
    FontLoader { id: hand; source: "qrc:/fonts/ReenieBeanie.ttf" }
}
