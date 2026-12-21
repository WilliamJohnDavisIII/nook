import QtQuick

// December: a string of small lights hung under the shelf, a few of them
// brightening and dimming in their own time.
Item {
    id: string
    property real unit: 1
    property bool still: false
    property bool paused: false

    readonly property real span: 150 * unit
    readonly property int spans: Math.max(1, Math.round(width / span))
    readonly property real step: width / spans
    readonly property real sag: 15 * unit
    readonly property var colours: ["#efb165", "#e07a6b", "#8dbb93", "#ecd98f", "#86aed0"]

    Canvas {
        id: wire
        anchors.fill: parent
        opacity: 0.4
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.strokeStyle = theme.foreground
            ctx.lineWidth = Math.max(1, string.unit)
            ctx.beginPath()
            ctx.moveTo(0, 0)
            for (let i = 0; i < string.spans; ++i)
                ctx.quadraticCurveTo((i + 0.5) * string.step, string.sag * 2, (i + 1) * string.step, 0)
            ctx.stroke()
        }
        onWidthChanged: requestPaint()
        Connections { target: theme; function onChanged() { wire.requestPaint() } }
    }

    Repeater {
        model: string.spans * 3
        delegate: Item {
            id: bulb
            required property int index
            readonly property real along: (index % 3 + 0.5) / 3
            readonly property color tint: string.colours[index * 7 % string.colours.length]
            x: (Math.floor(index / 3) + along) * string.step
            y: 4 * string.sag * along * (1 - along)

            property real glow: 0.8
            SequentialAnimation on glow {
                running: !string.still && !string.paused && bulb.index % 4 === 1
                loops: Animation.Infinite
                PauseAnimation { duration: 400 + bulb.index * 731 % 3700 }
                NumberAnimation { to: 0.25; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.8; duration: 1100; easing.type: Easing.InOutSine }
            }

            Image {
                anchors.centerIn: dot
                width: 44 * string.unit
                height: width
                source: "qrc:/glow.svg"
                sourceSize: Qt.size(96, 96)
                opacity: bulb.glow * (theme.dark ? 0.32 : 0.16)
            }
            Rectangle {
                id: dot
                x: -width / 2
                width: 6 * string.unit
                height: 9 * string.unit
                radius: width / 2
                color: bulb.tint
                opacity: 0.3 + bulb.glow * 0.7
            }
        }
    }
}
