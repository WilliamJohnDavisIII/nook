import QtQuick

// One line of the hint bar. Shows which button by its position rather than its
// letter, because this pad's letters don't match what the emulators call them.
Row {
    id: hint
    property string position: "south"
    property string keyLabel: ""
    property string label: ""
    property real unit: 1

    spacing: 9 * unit

    Item {
        id: glyph
        anchors.verticalCenter: parent.verticalCenter
        width: !gamepad.inUse ? keyText.implicitWidth + 14 * hint.unit : worded ? padText.implicitWidth : 22 * hint.unit
        height: 22 * hint.unit
        // Buttons with no place on the face are named instead.
        readonly property var words: ({ "dpad": "↑ ↓", "shoulder": "LB RB", "select": "SEL" })
        readonly property bool worded: words[hint.position] !== undefined

        Repeater {
            model: gamepad.inUse && !glyph.worded ? ["north", "east", "south", "west"] : []
            delegate: Rectangle {
                required property string modelData
                readonly property real dot: 7 * hint.unit
                width: dot
                height: dot
                radius: dot / 2
                x: modelData === "west" ? 0 : modelData === "east" ? glyph.width - dot : (glyph.width - dot) / 2
                y: modelData === "north" ? 0 : modelData === "south" ? glyph.height - dot : (glyph.height - dot) / 2
                color: modelData === hint.position ? theme.foreground : "transparent"
                border.color: theme.muted
                border.width: Math.max(1, hint.unit)
            }
        }

        Text {
            id: padText
            anchors.centerIn: parent
            visible: gamepad.inUse && glyph.worded
            text: glyph.worded ? glyph.words[hint.position] : ""
            color: theme.foreground
            font.pixelSize: Math.round(11 * hint.unit)
            font.family: "JetBrainsMono Nerd Font"
        }

        Rectangle {
            anchors.fill: parent
            visible: !gamepad.inUse
            color: "transparent"
            border.color: theme.muted
            border.width: Math.max(1, hint.unit)
            radius: Math.min(4, theme.radius)

            Text {
                id: keyText
                anchors.centerIn: parent
                text: hint.keyLabel
                color: theme.foreground
                font.pixelSize: Math.round(12 * hint.unit)
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: hint.label
        color: theme.foreground
        opacity: 0.72
        font.pixelSize: Math.round(15 * hint.unit)
    }
}
