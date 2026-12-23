import QtQuick

// The shadow of something standing here: `foot` is how soft it is where it stands, `head`
// at its top. The item is larger than the thing by `room` on every side, for it to fade in.
ShaderEffect {
    property real foot: 6
    property real head: 40
    property real room: head * 1.2
    property size span: Qt.size(width, height)
    property vector4d thing: Qt.vector4d(room, room, width - room, height - room)
    property real close: foot
    property real away: head
    fragmentShader: "qrc:/shaders/shadow.frag.qsb"
}
