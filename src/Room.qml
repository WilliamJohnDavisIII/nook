import QtQuick
import QtQuick.Effects

// The bookcase the games stand in. Drawn twice: all of it, and then, over the games, what's to
// the left of the shelf and the lamp, which stays put while the rest goes by. Both are kept as pictures until the light or the theme
// changes, so a still room costs nothing.
Item {
    id: room
    property RoomLight light
    property real unit: 1
    property bool front: false
    // How far the bookcase is from where it rests, in shelves, and the consoles in cubbyholes.
    property real slide: 0
    property real turn: 0
    // Out of focus, while something's held up close.
    property real soft: 0

    readonly property var finish: theme.finish
    readonly property string kind: "qrc:/room/kind" + finish.room + "-"
    readonly property string lit: "qrc:/room/" + finish.picture + "-"
    readonly property bool ready: [parts, own, before, ambient, lamp, sun, fire, shape, shade].every(p => p.status === Image.Ready)

    component Sheet: Image { visible: false; asynchronous: true; cache: true; smooth: true; mipmap: false }
    Sheet { id: parts; source: room.kind + "parts.webp" }
    Sheet { id: own; source: room.kind + "fixed.webp"; sourceSize.width: 1920 }
    Sheet { id: before; source: room.kind + "front.webp"; sourceSize.width: 1920 }
    Sheet { id: ambient; source: room.lit + "ambient.webp"; sourceSize.width: 1920 }
    Sheet { id: lamp; source: room.lit + "lamp.webp"; sourceSize.width: 1920 }
    Sheet { id: sun; source: room.lit + "window.webp"; sourceSize.width: 1920 }
    Sheet { id: fire; source: room.lit + "fire.webp"; sourceSize.width: 1920 }

    // The lamp's a picture of its own. It doesn't go anywhere.
    Sheet { id: shape; source: "qrc:/room/lamp-shape.webp" }
    Sheet { id: shade; source: room.lit + "shade.webp" }

    Component { id: blurred; MultiEffect { blurEnabled: true; blurMax: 32; blur: room.soft; autoPaddingEnabled: false } }
    ShaderEffect {
        anchors.fill: parent
        visible: room.ready
        layer.enabled: true
        layer.effect: room.soft > 0 ? blurred : null
        property real slide: room.slide
        property real turn: room.turn
        property real front: room.front ? 1 : 0
        property size span: Qt.size(width / room.unit, height / room.unit)
        property vector4d pale: room.finish.pale
        property vector4d dark: room.finish.dark
        property vector4d wall: room.finish.wall
        property vector4d ambientMix: room.light.ambient
        property vector4d lampMix: room.light.lampPart
        property vector4d windowMix: room.light.window
        property vector4d fireMix: room.light.fire
        property vector4d cubbyMix: room.light.cubby
        property var parts: parts
        property var fixedColour: own
        property var before: before
        property var ambientLight: ambient
        property var lampLight: lamp
        property var windowLight: sun
        property var fireLight: fire
        property var lampShape: shape
        property var lampLit: shade
        fragmentShader: "qrc:/shaders/room.frag.qsb"
    }
}
