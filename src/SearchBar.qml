import QtQuick

// The letters, for searching with a controller: left and right along the row,
// confirm to type the one you're on. A keyboard just types.
Row {
    id: keys
    property real unit: 1
    property int at: 0
    property bool active: false
    signal typed(string key)

    readonly property var all: "abcdefghijklmnopqrstuvwxyz0123456789".split("").concat(["space", "delete"])
    spacing: 3 * unit

    Repeater {
        model: keys.all
        delegate: Rectangle {
            required property string modelData
            required property int index
            readonly property bool on: keys.active && index === keys.at
            width: (modelData.length > 1 ? 60 : 34) * keys.unit
            height: 42 * keys.unit
            radius: Math.min(5 * keys.unit, theme.radius)
            color: on ? theme.foreground : "transparent"
            border.color: theme.muted
            border.width: on ? 0 : Math.max(1, keys.unit)
            opacity: on ? 1 : keys.active ? 0.75 : 0.45

            Text {
                anchors.centerIn: parent
                text: modelData === "space" ? "␣" : modelData === "delete" ? "⌫" : modelData.toUpperCase()
                color: parent.on ? theme.background : theme.foreground
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(18 * keys.unit)
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: keys.typed(modelData)
            }
        }
    }
}
