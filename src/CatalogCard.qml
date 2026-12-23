import QtQuick
import "room/things.js" as Things

// The back of the box: what Nook knows about the game, on a card under the clear sleeve. It comes round
// from the spine as the box turns over. A game on several discs has them fanned
// out from behind it, to pick one.
Item {
    id: card
    property real unit: 1
    property bool reducedMotion: false
    property RoomLight light
    // From gameAt().
    property var game: ({})
    property string lastPlayed: ""
    property int pickedDisc: 0
    // 0 with the box facing you, 1 with the card.
    property real turned: 0
    signal discPicked(int disc)

    readonly property int discs: game.discs || 1
    readonly property var look: library.look(game.system || "snes")

    width: paper.width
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
                opacity: chosen ? 1 : 0.62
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

    Item {
        id: paper
        readonly property var box: Things.boxes.back
        width: box[2] * card.unit
        height: box[3] * card.unit
        // Where on the case something is that's there in the room: across, up and out, in centimetres.
        function at(x, y) { const p = Things.at(x, y, 20.72); return [(p[0] - box[0]) * card.unit, (p[1] - box[1]) * card.unit] }
        readonly property var corner: at(4.2 - 6.15, 11.6 + 8.95)
        readonly property real wide: at(4.2 + 6.15, 0)[0] - corner[0]
        readonly property real firstLine: at(0, 11.4 + 1.28 * 3.5)[1]
        readonly property real pitch: at(0, 0)[1] - at(0, 1.28)[1]

        SoftShadow {
            opacity: 0.6
            foot: 26 * card.unit
            head: 40 * card.unit
            x: 8 * card.unit - room
            y: 14 * card.unit - room
            width: parent.width + room * 2
            height: parent.height + room * 2
        }
        Thing { name: card.turned || card.visible ? "back" : ""; unit: card.unit; light: card.light; shadow: 0 }
        // Eats clicks, so they don't land on the shelf behind.
        MouseArea { anchors.fill: parent }

        component Line: Ink { unit: card.unit; light: card.light }
        Column {
            x: paper.corner[0] + 50 * card.unit
            y: paper.corner[1] + 12 * card.unit
            width: paper.wide - 62 * card.unit
            Line {
                width: parent.width
                height: 46 * card.unit
                text: card.game.title || ""
                size: 42
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Math.round(25 * card.unit)
                elide: Text.ElideRight
                verticalAlignment: Text.AlignBottom
            }
            Row {
                spacing: 16 * card.unit
                Line { text: card.game.systemLabel || ""; size: 26; pen: "brown" }
                Line {
                    text: card.game.favourite ? "★ " + qsTr("Favourite") : card.game.sealed ? qsTr("Still sealed") : ""
                    size: 26
                    pen: card.game.favourite ? "red" : "brown"
                }
            }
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
                required property int index
                x: paper.corner[0] + 50 * card.unit
                y: paper.firstLine + paper.pitch * (index + 1) - height
                width: paper.wide - 68 * card.unit
                height: 31 * card.unit
                Line { id: what; text: modelData[0]; size: 31; pen: "brown"; anchors.bottom: parent.bottom }
                Line {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: parent.width - what.width - 16 * card.unit
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Math.max(1, Math.round(19 * card.unit))
                    text: modelData[1]
                    size: 31
                }
            }
        }
        Line {
            x: paper.corner[0] + 50 * card.unit
            y: paper.firstLine + paper.pitch * 9 - height
            width: paper.wide - 68 * card.unit
            text: card.game.fileName || ""
            elide: Text.ElideMiddle
            size: 22
            pen: "brown"
        }
    }
}
