import QtQuick

// Something on the shelf that melts away once you've moved past it. It drifts off a little and
// comes to a stop short of the side of the bookcase, going from its far side first. Coming
// back is the same, the other way round.
Item {
    id: leaving
    default property alias inside: held.data
    // How far past its last place it is, in games: gone altogether at 1.
    property real gone: 0
    // Where its left edge was, in the last place it stood, across the room.
    property real from: 392
    property real unit: 1
    readonly property real step: 358

    // The shelf slows as it arrives, so this is measured to go evenly in time, not in distance.
    readonly property real pace: Math.sqrt(1 - Math.max(0, Math.min(1, gone)))
    readonly property bool melting: gone > 0.001
    // It sets off with everything else, then runs out of the room it has.
    readonly property real drift: Math.max(40, Math.min(120, from - 268))

    visible: pace > 0.01
    transform: Translate { x: leaving.melting ? (leaving.gone * leaving.step - leaving.drift * (1 - Math.exp(-leaving.gone * leaving.step / leaving.drift))) * leaving.unit : 0 }

    // Drawn as one picture while it goes, so nothing inside it shows through. With room for
    // its shadow, which falls outside it.
    Item {
        id: whole
        readonly property int room: Math.ceil(90 * leaving.unit)
        x: -room
        y: -room
        width: leaving.width + room * 2
        height: leaving.height + room * 2
        layer.enabled: leaving.melting && leaving.visible
        layer.smooth: true
        layer.effect: ShaderEffect {
            property real kept: leaving.pace
            property size soft: Qt.size(7 * leaving.unit / width, 7 * leaving.unit / height)
            fragmentShader: "qrc:/shaders/melt.frag.qsb"
        }
        Item {
            id: held
            x: whole.room
            y: whole.room
            width: leaving.width
            height: leaving.height
        }
    }
}
