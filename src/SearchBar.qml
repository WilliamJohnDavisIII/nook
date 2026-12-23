import QtQuick
import "room/things.js" as Things

// The drawer, open: a tray of wooden letters, in two rows. With a controller the one you're on
// stands up out of the tray; a keyboard just types.
Item {
    id: keys
    property real unit: 1
    property int at: 0
    property bool active: false
    property RoomLight light
    signal typed(string key)

    readonly property int across: 19
    readonly property var all: "abcdefghijklmnopqrstuvwxyz0123456789".split("").concat(["space", "delete"])

    Thing {
        name: keys.enabled || keys.visible ? "tray" : ""
        unit: keys.unit
        light: keys.light
        shadow: 0
        x: box[0] * keys.unit
        y: box[1] * keys.unit
    }
    Repeater {
        model: keys.all
        delegate: Item {
            id: key
            required property string modelData
            required property int index
            readonly property bool on: keys.active && index === keys.at
            readonly property int column: index % keys.across
            readonly property int row: Math.floor(index / keys.across)
            readonly property var middle: Things.at(-22.2 + (column + 0.5) * 39.6 / 19, -2 - (row + 0.5) * 2.7, on ? 0.97 : 0.37)
            x: (middle[0] - 25) * keys.unit
            y: (middle[1] - 32) * keys.unit
            z: on ? 1 : 0
            width: 50 * keys.unit
            height: 64 * keys.unit

            Thing {
                visible: key.on
                name: key.on ? "tile" : ""
                unit: keys.unit
                light: keys.light
                shadow: 0
                place: key.middle[0]
                x: (Things.boxes.tile[0] - Things.at(-22.2 + 9.5 * 39.6 / 19, -6.05, 0.97)[0] + 25) * keys.unit
                y: (Things.boxes.tile[1] - Things.at(-22.2 + 9.5 * 39.6 / 19, -6.05, 0.97)[1] + 32) * keys.unit
            }
            Text {
                anchors.centerIn: parent
                readonly property real lit: Math.min(1, 0.45 + 0.75 * keys.light.on(key.middle[0]).y)
                text: key.modelData === "space" ? "␣" : key.modelData === "delete" ? "⌫" : key.modelData.toUpperCase()
                color: key.on ? Qt.rgba(0.61 * lit, 0.18 * lit, 0.13 * lit, 1) : hover.containsMouse ? "#5a3412" : "#33200f"
                font.family: "Noto Serif"
                font.weight: Font.DemiBold
                font.pixelSize: Math.round((key.modelData.length > 1 ? 23 : 28) * keys.unit)
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: keys.typed(key.modelData)
            }
        }
    }
}
