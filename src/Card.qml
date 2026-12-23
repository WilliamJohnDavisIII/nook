import QtQuick

// A card in a drawer's brass holder, written on by hand. Long words are written smaller.
Item {
    id: card
    property string text: ""
    property string under: ""
    property real size: 65
    property real underSize: 38
    property real unit: 1
    property RoomLight light
    readonly property vector4d lit: light ? light.on(560) : Qt.vector4d(1, 1, 1, 1)
    readonly property real dim: Math.min(1, Math.max(0.35, lit.y))
    rotation: -0.35

    // A short stroke of the pen after the words, for while you're typing.
    property bool caret: false
    readonly property bool both: under !== ""
    Text {
        id: line
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: (card.both ? -0.20 : 0.06) * card.size * card.unit
        // The size it fits at, if not the one asked for.
        readonly property real fit: Math.min(1, 0.96 * parent.width / Math.max(1, measure.advanceWidth))
        horizontalAlignment: Text.AlignHCenter
        text: card.text
        elide: Text.ElideRight
        color: Qt.rgba(0.165 * card.dim, 0.19 * card.dim, 0.285 * card.dim, 1)
        font.family: hand.name
        font.pixelSize: Math.max(1, Math.round(card.size * card.unit * Math.max(0.42, fit)))
        TextMetrics { id: measure; font.family: hand.name; font.pixelSize: Math.max(1, Math.round(card.size * card.unit)); text: card.text }
    }
    Rectangle {
        visible: card.caret
        x: Math.min(card.width - width, card.width / 2 + line.contentWidth / 2 + 5 * card.unit)
        anchors.verticalCenter: line.verticalCenter
        width: Math.max(1, 2.5 * card.unit)
        height: 34 * card.unit
        radius: width / 2
        rotation: 4
        color: line.color
    }
    Text {
        visible: card.both
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 0.42 * card.size * card.unit
        horizontalAlignment: Text.AlignHCenter
        text: card.under
        elide: Text.ElideMiddle
        fontSizeMode: Text.HorizontalFit
        minimumPixelSize: Math.max(1, Math.round(card.underSize * card.unit * 0.5))
        color: Qt.rgba(0.40 * card.dim, 0.28 * card.dim, 0.18 * card.dim, 1)
        font.family: hand.name
        font.pixelSize: Math.max(1, Math.round(card.underSize * card.unit))
    }
    FontLoader { id: hand; source: "qrc:/fonts/ReenieBeanie.ttf" }
}
