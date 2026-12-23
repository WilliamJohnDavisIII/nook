import QtQuick
import "room/things.js" as Things

// Something kept on a shelf, standing where it was rendered unless it's moved along.
Item {
    id: thing
    property string name: ""
    property real unit: 1
    property RoomLight light
    // Where its middle is, across the room, for how much of the lamp it gets.
    property real place: box[0] + box[2] / 2
    property vector4d tint: Qt.vector4d(1, 1, 1, 1)
    property real breath: 0
    property real ear: 0
    property real tail: 0
    // How dark it is on the shelf under it, and how far that reaches past it.
    property real shadow: 0.6
    readonly property var box: Things.boxes[name] || [0, 0, 1, 1]
    readonly property bool ready: picture.status === Image.Ready

    width: box[2] * unit
    height: box[3] * unit

    SoftShadow {
        visible: thing.shadow > 0
        opacity: thing.shadow
        foot: 7 * thing.unit
        head: 7 * thing.unit
        room: 14 * thing.unit
        x: thing.width * 0.02 - room - 4 * thing.unit
        width: thing.width * 0.96 + room * 2
        y: thing.height - 14 * thing.unit - room
        height: 15 * thing.unit + room * 2
    }
    Image { id: picture; visible: false; asynchronous: true; source: thing.name === "" ? "" : "qrc:/room/thing-" + thing.name + ".webp" }
    ShaderEffect {
        anchors.fill: parent
        visible: thing.ready
        property var source: picture
        property vector4d ambientMix: thing.light.ambient
        readonly property real reach: thing.light.reach(thing.place) / thing.light.reach(thing.box[0] + thing.box[2] / 2)
        property vector4d lampMix: Qt.vector4d(thing.light.lampPart.x * reach, thing.light.lampPart.y * reach, thing.light.lampPart.z * reach, 0)
        property vector4d windowMix: thing.light.window
        property vector4d fireMix: thing.light.fire
        property vector4d tint: thing.tint
        property real breath: thing.breath
        property real ear: thing.ear
        property real tail: thing.tail
        fragmentShader: "qrc:/shaders/thing.frag.qsb"
    }
}
