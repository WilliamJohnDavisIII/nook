import QtQuick

// One line of the hint bar. Shows which button by its position rather than its
// letter, because this pad's letters don't match what the emulators call them.
Item {
    id: hint
    property string position: "south"
    property string keyLabel: ""
    property string label: ""
    property real unit: 1
    // How brightly the room lights it.
    property real lit: 1

    width: words.width
    height: words.height
    FontLoader { id: hand; source: "qrc:/fonts/ReenieBeanie.ttf" }

    // A small paper tag.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.90 * hint.lit, 0.79 * hint.lit, 0.59 * hint.lit, 1)
        border.color: Qt.rgba(0.70 * hint.lit, 0.58 * hint.lit, 0.40 * hint.lit, 1)
        border.width: Math.max(1, hint.unit)
        radius: 2 * hint.unit
    }
    Row {
        id: words
        spacing: 8 * hint.unit
        leftPadding: 10 * hint.unit
        rightPadding: 12 * hint.unit
        topPadding: 5 * hint.unit
        bottomPadding: 4 * hint.unit

        Item {
            id: glyph
            anchors.verticalCenter: parent.verticalCenter
            width: !gamepad.inUse ? keyText.implicitWidth + 14 * hint.unit : worded ? padText.implicitWidth : 22 * hint.unit
            height: 22 * hint.unit
            // Buttons with no place on the face are named instead.
            readonly property var names: ({ "dpad": "↑ ↓", "shoulder": "LB RB", "select": "SEL", "start": "START" })
            readonly property bool worded: names[hint.position] !== undefined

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
                    color: modelData === hint.position ? "#5d452e" : "transparent"
                    border.color: "#8a6d4c"
                    border.width: Math.max(1, hint.unit)
                }
            }

            Text {
                id: padText
                anchors.centerIn: parent
                visible: gamepad.inUse && glyph.worded
                text: glyph.worded ? glyph.names[hint.position] : ""
                color: "#5d452e"
                font.pixelSize: Math.round(11 * hint.unit)
                font.family: "JetBrainsMono Nerd Font"
            }

            Rectangle {
                anchors.fill: parent
                visible: !gamepad.inUse
                color: "transparent"
                border.color: "#8a6d4c"
                border.width: Math.max(1, hint.unit)
                radius: Math.min(4, theme.radius)

                Text {
                    id: keyText
                    anchors.centerIn: parent
                    text: hint.keyLabel
                    color: "#5d452e"
                    font.pixelSize: Math.round(12 * hint.unit)
                    font.family: "JetBrainsMono Nerd Font"
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
            color: "#2a3149"
            font.family: hand.name
            font.pixelSize: Math.round(25 * hint.unit)
        }
    }
}
