import QtQuick

// The light in the room: how much of each there is, by the lamp and the hour. The room is
// drawn with it, and whatever stands in the room asks it what falls there.
QtObject {
    id: light
    property bool lampOn: true
    property bool still: false
    // Turned down, for a game being loaded.
    property bool low: false
    // The room is a little dark for a moment, until the lamp warms up.
    property bool awake: false

    // The lamp takes a moment to warm up.
    property real warm: !awake ? 0.12 : !lampOn ? 0 : low ? 0.52 : 1
    Behavior on warm { enabled: !light.still; NumberAnimation { duration: light.low ? 700 : 420; easing.type: Easing.InOutSine } }
    // Old wiring: once in a while it dips, and you're not sure you saw it.
    property real dip: 0
    readonly property real lamp: warm * (1 - dip)
    property Timer wiring: Timer {
        running: light.lampOn && light.awake && !light.still && !launcher.running
        interval: 45000
        repeat: true
        onTriggered: { interval = 40000 + Math.random() * 90000; light.dipping.restart() }
    }
    property SequentialAnimation dipping: SequentialAnimation {
        NumberAnimation { target: light; property: "dip"; to: 0.05; duration: 60 }
        NumberAnimation { target: light; property: "dip"; to: 0.01; duration: 50 }
        NumberAnimation { target: light; property: "dip"; to: 0.035; duration: 70 }
        NumberAnimation { target: light; property: "dip"; to: 0; duration: 160 }
    }
    readonly property real night: season.night

    // New Year's: fireworks, a street or two away. You see them on the walls.
    property real flash: 0
    property var flare: [0, 0, 0]
    readonly property real flared: flash * flash * night
    property Timer rockets: Timer {
        running: season.day === "fireworks" && light.night > 0.3 && light.awake && !light.still && !launcher.running
        interval: 1800
        repeat: true
        onTriggered: {
            const colours = [[1, 0.55, 0.2], [1, 0.25, 0.28], [0.3, 0.55, 1], [0.35, 0.9, 0.45], [0.95, 0.8, 0.6]]
            light.flare = colours[Math.floor(Math.random() * colours.length)]
            light.burst.restart()
            // Often two or three close together, then a wait.
            interval = Math.random() < 0.45 ? 1300 + Math.random() * 500 : 2600 + Math.random() * 3600
        }
    }
    property SequentialAnimation burst: SequentialAnimation {
        NumberAnimation { target: light; property: "flash"; to: 1; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: light; property: "flash"; to: 0; duration: 1100; easing.type: Easing.OutQuad }
    }

    readonly property var mixes: theme.finish.light
    function blend(part) {
        const m = mixes, day = 1 - night, off = 1 - lamp, c = [0, 0, 0]
        for (let i = 0; i < 3; ++i)
            c[i] = night * (lamp * m.night[part][i] + off * m.dark[part][i]) + day * (lamp * m.day[part][i] + off * m.dayoff[part][i])
        // Low sun is amber.
        if (part === "window") {
            const w = season.day === "halloween" ? 1 : season.warmth
            c[0] += w * 0.30; c[1] += w * 0.12; c[2] *= 1 - 0.45 * w
            for (let i = 0; i < 3; ++i)
                c[i] += flared * flare[i] * 0.95
        }
        return Qt.vector4d(c[0], c[1], c[2], 0)
    }
    readonly property vector4d ambient: blend("ambient")
    readonly property vector4d lampPart: blend("lamp")
    readonly property vector4d window: blend("window")
    readonly property vector4d fire: blend("fire")
    readonly property vector4d cubby: blend("cubby")

    // Paper out on the front of the bookcase, bright enough to read.
    readonly property real tag: 0.76 + 0.24 * (1 - night) + 0.12 * night * lamp

    // How much of the lamp gets there: most just past the shade, which keeps its light off what's behind it.
    function reach(x) {
        const d = (x - 760) / 620
        return 1 / (1 + (x > 760 ? d * d * 1.5 : d * d * 2.6))
    }

    // What falls on something standing on the shelf, across at x in the room's own units
    // (the lamp hangs at 395). Kept high enough that a cover can always be read.
    function on(x) {
        const near = reach(x), day = 1 - night
        const byLamp = lamp * (night * near * 0.94 + day * near * 0.3)
        const base = night * (0.13 + 0.27 * (1 - lamp)) + day * 0.68
        const glow = night * (0.05 + 0.05 * (1 - lamp))
        const sky = flared * 0.16
        return Qt.vector4d(byLamp + base * (1 - 0.12 * night) + glow * 1.5 + sky * flare[0], byLamp * 0.92 + base + glow * 0.8 + sky * flare[1], byLamp * 0.72 + base * (1 + 0.16 * night) + glow * 0.4 + sky * flare[2], 0)
    }
}
