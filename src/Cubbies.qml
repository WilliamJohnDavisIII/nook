import QtQuick

// The consoles in their cubbyholes, down the left. The one you're on is always at the same
// height, with its light on; the others are above and below it in shelf order.
Item {
    id: cubbies
    property real unit: 1
    property bool reducedMotion: false
    property RoomLight light
    // Off its shelf, being loaded: 1 when it's gone.
    property real away: 0
    signal chosen(string id)

    // How far the column is from where it rests, in cubbyholes.
    property real turn: 0
    readonly property var shelves: library.total > 0 ? library.shelves : library.lineup("").map(c => ({ id: c.id, label: c.label }))
    readonly property int at: Math.max(0, shelves.findIndex(s => s.id === library.shelf))
    // With enough of them to fill the column they go round it, and the last is above the first.
    readonly property bool ring: library.total > 0 && shelves.length / 2 * 134.4 > Math.max(560, height / unit - 440)
    readonly property vector4d around: light.on(180)

    width: 228 * unit
    height: parent ? parent.height : 0
    clip: true

    Repeater {
        model: cubbies.shelves
        delegate: Item {
            id: hole
            required property int index
            required property var modelData
            readonly property int place: index - cubbies.at
            // Where it is from the one you're on, in cubbyholes: whichever way round is nearer.
            readonly property real spot: {
                const along = place + cubbies.turn, count = cubbies.shelves.length
                return cubbies.ring ? along - count * Math.floor(along / count + 0.5) : along
            }
            readonly property var entry: modelData
            readonly property real middle: 500 + spot * 134.4
            visible: middle > -60 && middle * cubbies.unit < cubbies.height + 60 * cubbies.unit
            // How much it's under the light.
            readonly property real lit: Math.max(0, 1 - Math.abs(spot))
            readonly property string system: entry ? entry.id : ""
            readonly property bool console_: entry !== null && !["recent", "favourites"].includes(system)
            readonly property bool here: place === 0
            x: 14 * cubbies.unit
            y: (middle - 57) * cubbies.unit
            width: 197 * cubbies.unit
            height: 114 * cubbies.unit
            clip: true

            // Its shadow on the back of the cubby, to the left of it and very soft, and the
            // darker bit right under it.
            SoftShadow {
                visible: picture.visible
                opacity: picture.opacity * (hole.here ? 0.5 : 0.42)
                foot: 12 * cubbies.unit
                head: 26 * cubbies.unit
                x: picture.x + (picture.width - picture.paintedWidth) / 2 - room - 9 * cubbies.unit
                y: picture.y + picture.height - picture.paintedHeight * 0.92 - room
                width: picture.paintedWidth + room * 2
                height: picture.paintedHeight * 0.92 + room * 2 - 2 * cubbies.unit
            }
            SoftShadow {
                visible: picture.visible
                opacity: picture.opacity * 0.62
                foot: 5 * cubbies.unit
                head: 5 * cubbies.unit
                room: 8 * cubbies.unit
                readonly property real wide: picture.paintedWidth * picture.look.footprint
                x: picture.x + (picture.width - wide) / 2 - room
                y: picture.y + picture.height - 6 * cubbies.unit - room
                width: wide + room * 2
                height: 8 * cubbies.unit + room * 2
            }
            Image {
                id: picture
                visible: hole.console_ && opacity > 0
                opacity: hole.here ? 1 - cubbies.away : 1
                readonly property var look: library.look(hole.system)
                width: Math.min(164, look.consoleWidth * 0.58) * cubbies.unit
                height: 101 * cubbies.unit
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: 10 * cubbies.unit
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8 * cubbies.unit
                verticalAlignment: Image.AlignBottom
                fillMode: Image.PreserveAspectFit
                source: hole.console_ ? library.consoleArt(hole.system) : ""
                sourceSize.width: Math.ceil(300 * cubbies.unit)
                smooth: true
                mipmap: true
                layer.enabled: true
                layer.effect: ShaderEffect {
                    readonly property real base: hover.containsMouse ? 1 : (0.5 + 0.4 * (1 - cubbies.light.night)) * (hole.middle < 200 ? 0.55 : 1)
                    property real k: base + (1 - base) * hole.lit
                    property vector4d near: Qt.vector4d(cubbies.around.x * k + 0.02 + 0.30 * hole.lit, cubbies.around.y * k + 0.02 + 0.25 * hole.lit, cubbies.around.z * k + 0.02 + 0.18 * hole.lit, 0)
                    property vector4d far: near
                    fragmentShader: "qrc:/shaders/lit.frag.qsb"
                }
            }
            Card {
                visible: hole.entry !== null && !hole.console_
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 8 * cubbies.unit
                width: 150 * cubbies.unit
                height: parent.height
                unit: cubbies.unit
                light: null
                Rectangle { z: -1; anchors.centerIn: parent; width: 150 * cubbies.unit; height: 62 * cubbies.unit; color: "#e6d6b2"; opacity: hole.here ? 1 : 0.55; radius: 2 }
                text: hole.entry ? hole.entry.label : ""
                size: 34
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                enabled: hole.entry !== null
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: cubbies.chosen(hole.system)
            }
        }
    }
}
