import QtQuick

// The back of the box: what Nook knows about the game, on a card. It comes round
// from the spine as the box turns over. A game on several discs has them fanned
// out from behind it, to pick one.
Item {
    id: card
    property real unit: 1
    property bool reducedMotion: false
    // From gameAt().
    property var game: ({})
    property string lastPlayed: ""
    property int pickedDisc: 0
    // 0 with the box facing you, 1 with the card.
    property real turned: 0
    signal discPicked(int disc)

    readonly property int discs: game.discs || 1
    readonly property var look: library.look(game.system || "snes")

    width: 470 * unit
    height: paper.height
    visible: turned > 0.5

    // 0 to 1 over the second half of the turn.
    readonly property real shown: Math.max(0, turned * 2 - 1)

    function timeText(seconds) {
        if (!seconds)
            return qsTr("None yet")
        if (seconds < 60)
            return qsTr("Under a minute")
        const minutes = Math.floor(seconds / 60)
        if (minutes < 60)
            return qsTr("%1 min").arg(minutes)
        return minutes % 60 === 0 ? qsTr("%1 h").arg(Math.floor(minutes / 60))
                                  : qsTr("%1 h %2 min").arg(Math.floor(minutes / 60)).arg(minutes % 60)
    }

    transform: Rotation {
        origin.x: card.width / 2
        origin.y: card.height / 2
        axis { x: 0; y: 1; z: 0 }
        angle: -88 * (1 - card.shown)
    }

    Item {
        visible: card.discs > 1
        anchors.verticalCenter: paper.verticalCenter
        x: paper.width
        width: 1
        height: 320 * card.unit

        Repeater {
            model: card.discs > 1 ? Math.min(card.discs, 6) : 0
            delegate: Item {
                id: held
                required property int index
                readonly property int count: Math.min(card.discs, 6)
                readonly property bool chosen: card.pickedDisc === index
                width: 320 * card.unit
                height: width
                y: chosen ? -12 * card.unit : 0
                z: chosen ? count + 1 : count - index
                x: -width + width * 0.96 * (index + 1) / count * card.shown
                opacity: chosen ? 1 : 0.5
                Behavior on y { enabled: !card.reducedMotion; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on opacity { enabled: !card.reducedMotion; NumberAnimation { duration: 200 } }

                Disc {
                    anchors.fill: parent
                    kind: card.look.disc || "silver"
                    hue: card.game.hue || 0
                    rotation: card.look.disc === "umd" ? 0 : held.index * 41
                }
                Text {
                    // Out on the part the disc in front leaves showing.
                    x: parent.width * 0.88 - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: held.index + 1
                    color: card.look.disc === "black" ? "white" : "#26262c"
                    font.family: "Noto Serif"
                    font.pixelSize: Math.round(parent.width * 0.1)
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.discPicked(held.index)
                }
            }
        }
    }

    Rectangle {
        id: paper
        width: parent.width
        height: words.height + 64 * card.unit
        color: theme.surface
        radius: Math.min(6 * card.unit, theme.radius)
        border.color: Qt.alpha(theme.foreground, 0.16)
        border.width: 1

        // The margin line of an index card.
        Rectangle {
            x: 26 * card.unit
            width: Math.max(1, card.unit)
            height: parent.height
            color: theme.accent
            opacity: 0.45
        }
        // Eats clicks, so they don't land on the shelf behind.
        MouseArea { anchors.fill: parent }

        Column {
            id: words
            x: 46 * card.unit
            y: 30 * card.unit
            width: parent.width - 76 * card.unit
            spacing: 0

            Item {
                width: parent.width
                height: 24 * card.unit
                Text {
                    text: card.game.systemLabel || ""
                    color: theme.foreground
                    opacity: 0.6
                    font.pixelSize: Math.round(14 * card.unit)
                    font.letterSpacing: 1.4 * card.unit
                    font.capitalization: Font.AllUppercase
                }
                Text {
                    anchors.right: parent.right
                    text: card.game.favourite ? "★ " + qsTr("Favourite") : card.game.sealed ? qsTr("Still sealed") : ""
                    color: card.game.favourite ? theme.accent : theme.foreground
                    opacity: card.game.favourite ? 1 : 0.6
                    font.pixelSize: Math.round(14 * card.unit)
                }
            }
            Text {
                width: parent.width
                text: card.game.title || ""
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: theme.foreground
                font.family: "Noto Serif"
                font.pixelSize: Math.round(31 * card.unit)
                bottomPadding: 14 * card.unit
            }
            Repeater {
                model: [
                    [qsTr("Time played"), card.timeText(card.game.playSeconds)],
                    [qsTr("Times played"), String(card.game.playCount || 0)],
                    [qsTr("Last played"), card.lastPlayed],
                    [qsTr("Plays on"), launcher.emulatorFor(card.game.system || "")]
                ].concat(card.discs > 1 ? [[qsTr("Discs"), qsTr("%1 of %2").arg(card.pickedDisc + 1).arg(card.discs)]] : [])
                delegate: Item {
                    required property var modelData
                    width: words.width
                    height: 42 * card.unit
                    Rectangle { width: parent.width; height: 1; color: theme.foreground; opacity: 0.14 }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData[0]
                        color: theme.foreground
                        opacity: 0.6
                        font.pixelSize: Math.round(16 * card.unit)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 150 * card.unit
                        width: parent.width - x
                        elide: Text.ElideRight
                        text: modelData[1]
                        color: theme.foreground
                        font.pixelSize: Math.round(17 * card.unit)
                    }
                }
            }
            Rectangle { width: parent.width; height: 1; color: theme.foreground; opacity: 0.14 }
            Text {
                width: parent.width
                topPadding: 14 * card.unit
                text: card.game.fileName || ""
                elide: Text.ElideMiddle
                color: theme.foreground
                opacity: 0.5
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.round(12 * card.unit)
            }
        }
    }
}
