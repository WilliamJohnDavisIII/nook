import QtQuick
import QtQuick.Effects
import QtQuick.Particles

// Loading a game the way you would: the box comes forward, what's in it slides
// out, and it goes into the console it belongs to. Keep holding confirm and it
// waits in your hand, for blowing on a cartridge or looking a disc over.
//
// The box itself is the one on the shelf, film and all, which follows show and put.
// All that's drawn here is what comes out of it and the console.
Item {
    id: ritual
    property real unit: 1
    // The GameCard being loaded.
    property var card: null
    property string system: "snes"
    property string art: ""
    property string title: ""
    property int hue: 200
    property bool sealed: false
    // Whether confirm is still down.
    property bool held: false
    // Where the boxes stand.
    property real floorY: 688 * unit

    // "", opening, wrap, hold, going, leaving
    property string phase: ""
    readonly property bool busy: phase !== ""

    // How far along each part is, 0 to 1.
    property real show: 0
    property real hop: 0
    property real out: 0
    property real put: 0
    property real travel: 0
    property real enter: 0
    property real lit: 0
    property real dim: 0
    property real over: 0
    property real light: 0

    // The drawer should fade now.
    signal leaving()
    signal launch()

    // How far the box steps aside, and how small it stands there.
    readonly property real boxShift: 300 * unit
    readonly property real boxScale: 0.7
    // Held up close while its wrap comes off, about as big as there's room for.
    property real near: 0
    readonly property real nearScale: card ? Math.max(boxScale, Math.min(1.5, 520 * unit / card.boxHeight, 500 * unit / card.boxWidth)) : boxScale
    readonly property real shownScale: mix(boxScale, nearScale, near)
    readonly property real shownShift: mix(boxShift, 40 * unit, near)

    readonly property var look: library.look(system)
    readonly property bool cartridge: look.holds === "cart"

    // How each console takes a game. behind: it goes down behind the top edge.
    // slot: into an opening part way down the picture. front: laid flat and slid
    // in under the raised flap, whose edge is top. lid: a disc laid flat on the
    // round lid. edge: a disc turned on its side into an upright slit. Places are
    // shares of the picture's width and height, measured off the 3D models by
    // art/consoles/render.mjs.
    readonly property var ways: ({
        nes: { way: "front", x: 0.3905, y: 0.7236, top: 0.4947, size: 0.466, flat: 0.3 },
        snes: { way: "slot", x: 0.5, y: 0.271, size: 0.628, rest: 0.35 },
        n64: { way: "slot", x: 0.5, y: 0.1814, size: 0.41, rest: 0.36 },
        gc: { way: "lid", x: 0.5, y: 0.2498, size: 0.5, flat: 0.436 },
        wii: { way: "edge", x: 0.1828, y: 0.3629, size: 0.761, thin: 0.03 },
        gb: { way: "behind", x: 0.47, size: 0.6 },
        gbc: { way: "behind", x: 0.469, size: 0.69 },
        gba: { way: "behind", x: 0.494, size: 0.39 },
        nds: { way: "behind", x: 0.5, size: 0.21 },
        genesis: { way: "slot", x: 0.587, y: 0.183, size: 0.355, rest: 0.42 },
        dreamcast: { way: "lid", x: 0.5, y: 0.253, size: 0.59, flat: 0.524 },
        ps1: { way: "lid", x: 0.5, y: 0.2236, size: 0.42, flat: 0.389 },
        ps2: { way: "edge", x: 0.6745, y: 0.3551, size: 0.649, thin: 0.035 },
        psp: { way: "behind", x: 0.5, size: 0.37 }
    })
    readonly property var way: ways[system] || ways.snes

    function start(game, isSealed) {
        stopAll()
        system = game.system
        art = game.art
        title = game.title
        hue = game.hue
        sealed = isSealed
        opened = false
        out = 0; put = 0; travel = 0; enter = 0; lit = 0; dim = 0; over = 0; light = 0
        phase = "opening"
        opening.restart()
    }

    // Straight to the game.
    function skip() {
        if (phase === "" || phase === "leaving")
            return
        stopAll()
        phase = "leaving"
        ritual.leaving()
        away.restart()
    }

    // Back on the shelf. Once it's in the console, it's in.
    function cancel() {
        if (phase === "" || phase === "leaving")
            return false
        stopAll()
        phase = ""
        opened = false
        back.restart()
        return true
    }

    // After the game: what you were playing is back in its box, which steps back
    // onto the shelf.
    function comeBack() {
        stopAll()
        phase = ""
        out = 0; put = 0; travel = 0; enter = 0; lit = 0; dim = 0; over = 0
        rewrap()
        near = 0
        if (show > 0)
            settle.restart()
    }

    // --- the wrap

    readonly property var film: card ? card.film : null
    // It's being taken off for you.
    property bool easy: false
    property bool opened: false
    property real tornAt: 0
    readonly property string wrapHint: easy ? qsTr("Opening it")
        : card && card.byMouse ? qsTr("Drag the wrap off") + "  ·  " + qsTr("Enter opens it for you")
        : qsTr("Pull off the wrap") + "  ·  " + qsTr("Play opens it for you")

    // Play pressed again: the wrap first, then whatever's left of the show.
    function press() {
        if (phase === "wrap" && !easy) {
            easy = true
            film.finish()
        } else {
            skip()
        }
    }

    function rewrap() {
        if (!card)
            return
        card.film.clear()
        card.filmShown = 1
        opened = false
    }

    function wrap() {
        if (!sealed || !film) {
            contents.restart()
            return
        }
        easy = false
        tornAt = 0
        phase = "wrap"
        film.begin()
        card.filmShown = 0
        film.pull(gamepad.lean.x, gamepad.lean.y)
        sounds.play("pick")
        gamepad.rumble(0, 0.18, 40)
    }

    Connections {
        target: gamepad
        enabled: ritual.phase === "wrap"
        function onLeanChanged() { ritual.card.byMouse = false; ritual.film.pull(gamepad.lean.x, gamepad.lean.y) }
    }
    Connections {
        target: ritual.film
        enabled: ritual.phase === "wrap"
        function onTore(amount) {
            // It gives many times a second. The ear wants fewer.
            const now = Date.now()
            if (now - ritual.tornAt < 85 + Math.random() * 60)
                return
            const zip = ritual.tornAt === 0 && !ritual.card.cardboard
            ritual.tornAt = zip ? now + 260 : now
            sounds.play(zip ? "strip" : "tear" + (1 + Math.floor(Math.random() * 3)))
            gamepad.rumble(0.12 + 0.3 * amount, 0.3 + 0.5 * amount, 70)
        }
        function onCameOff() {
            sounds.play("crumple")
            gamepad.rumble(0.35, 0.6, 110)
            ritual.phase = "opening"
            ritual.opened = true
            freed.restart()
            stepAside.restart()
        }
    }
    // The film has dropped clear by the time the box moves off.
    SequentialAnimation {
        id: stepAside
        PauseAnimation { duration: 520 }
        NumberAnimation { target: ritual; property: "near"; to: 0; duration: 440; easing.type: Easing.InOutCubic }
    }
    // What's inside starts out while the film is still coming down.
    Timer { id: freed; interval: 900; onTriggered: if (ritual.phase === "opening") contents.restart() }

    function stopAll() {
        freed.stop()
        stepAside.stop()
        endHold()
        for (const running of [opening, contents, going, away, back, settle])
            running.stop()
        hop = 0
    }

    function reach() {
        if (!held) {
            phase = "going"
            going.restart()
            return
        }
        phase = "hold"
        if (cartridge)
            sounds.hold("blow")
        else
            sounds.play("flip")
    }

    function endHold() {
        if (phase === "hold" && cartridge)
            sounds.release("blow")
    }

    onHeldChanged: {
        if (held || phase !== "hold")
            return
        endHold()
        gamepad.stopRumble()
        phase = "going"
        going.restart()
    }

    // Breath through the pad, while it lasts.
    Timer {
        running: ritual.phase === "hold" && ritual.cartridge
        interval: 110
        repeat: true
        triggeredOnStart: true
        onTriggered: gamepad.rumble(0.1, 0.16 + Math.random() * 0.14, 160)
    }
    NumberAnimation on light {
        running: ritual.phase === "hold" && !ritual.cartridge
        from: 0; to: 360
        duration: 5200
        loops: Animation.Infinite
    }
    states: State {
        name: "turned"
        when: ritual.phase === "hold" && !ritual.cartridge
        PropertyChanges { ritual.over: ritual.look.holds === "umd" ? 28 : 180 }
    }
    transitions: Transition { NumberAnimation { property: "over"; duration: 420; easing.type: Easing.InOutCubic } }

    SequentialAnimation {
        id: opening
        ScriptAction { script: { sounds.play("lift"); gamepad.rumble(0, 0.25, 30) } }
        ParallelAnimation {
            NumberAnimation { target: ritual; property: "near"; to: ritual.sealed ? 1 : 0; duration: 400; easing.type: Easing.InOutCubic }
            NumberAnimation { target: ritual; property: "show"; to: 1; duration: 400; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                NumberAnimation { target: ritual; property: "hop"; to: 1; duration: 190; easing.type: Easing.OutQuad }
                NumberAnimation { target: ritual; property: "hop"; to: 0; duration: 210; easing.type: Easing.InQuad }
            }
        }
        ScriptAction { script: ritual.wrap() }
    }

    SequentialAnimation {
        id: contents
        ScriptAction { script: sounds.play("slide") }
        NumberAnimation { target: ritual; property: "out"; to: 1; duration: 480; easing.type: Easing.OutCubic }
        ScriptAction { script: ritual.reach() }
    }

    SequentialAnimation {
        id: going
        ParallelAnimation {
            NumberAnimation { target: ritual; property: "put"; to: 1; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: ritual; property: "travel"; to: 1; duration: 600; easing.type: Easing.InOutCubic }
        }
        NumberAnimation { target: ritual; property: "enter"; to: 1; duration: 300; easing.type: Easing.InQuad }
        ScriptAction {
            script: {
                sounds.play("insert")
                gamepad.rumble(0.8, 0.45, 90)
                ritual.phase = "leaving"
            }
        }
        NumberAnimation { target: ritual; property: "lit"; to: 1; duration: 260; easing.type: Easing.OutQuad }
        ScriptAction { script: ritual.leaving() }
        PauseAnimation { duration: 80 }
        NumberAnimation { target: ritual; property: "dim"; to: 1; duration: 400; easing.type: Easing.InOutQuad }
        ScriptAction { script: ritual.launch() }
    }

    SequentialAnimation {
        id: away
        NumberAnimation { target: ritual; property: "dim"; to: 1; duration: 200; easing.type: Easing.OutQuad }
        // Long enough for the drawer's own fade, and the music's.
        PauseAnimation { duration: 220 }
        ScriptAction { script: ritual.launch() }
    }

    ParallelAnimation {
        id: back
        ScriptAction { script: if (ritual.film) ritual.film.clear() }
        NumberAnimation { target: ritual.card; property: "filmShown"; to: 1; duration: 260 }
        NumberAnimation { target: ritual; property: "near"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
        NumberAnimation { target: ritual; properties: "out,travel,enter,lit"; to: 0; duration: 300; easing.type: Easing.InOutCubic }
        NumberAnimation { target: ritual; properties: "put,over,dim"; to: 0; duration: 240 }
        NumberAnimation { target: ritual; property: "show"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
    }
    SequentialAnimation {
        id: settle
        PauseAnimation { duration: 160 }
        NumberAnimation { target: ritual; property: "show"; to: 0; duration: 520; easing.type: Easing.OutCubic }
    }

    // --- where everything is

    function mix(a, b, t) { return a + (b - a) * t }

    readonly property real boxHeight: (card ? card.boxHeight : 300 * unit) * boxScale
    readonly property real boxWidth: (card ? card.frontShown + card.spineShown : 300 * unit) * boxScale
    readonly property real boxCentre: width / 2 - boxShift
    readonly property real boxTop: floorY - boxHeight
    readonly property real boxRight: boxCentre + boxWidth / 2

    // In your hand.
    readonly property real handWidth: cartridge
        ? Math.min(boxWidth * 0.84, 190 * unit * thing.aspect)
        : Math.min(boxHeight * 0.92, 300 * unit)
    readonly property real handHeight: handWidth / thing.aspect
    readonly property real insideX: cartridge ? boxCentre + (card ? card.spineShown : 0) * boxScale / 2 : boxRight - handWidth / 2
    readonly property real insideY: cartridge ? boxTop + handHeight / 2 : floorY - boxHeight / 2
    readonly property real handX: cartridge ? insideX : boxRight + handWidth / 2 + 14 * unit
    readonly property real handY: cartridge ? boxTop - handHeight / 2 - 12 * unit : insideY

    // The console, all of them about as tall as each other so each is worth looking at.
    readonly property real consoleWidth: Math.min(440 * unit, 290 * unit / look.openRatio)
    readonly property real consoleHeight: consoleWidth * look.openRatio
    readonly property real consoleX: width / 2 + 300 * unit - consoleWidth / 2
    readonly property real consoleY: floorY - consoleHeight

    // Over the console, and in it.
    readonly property real fit: consoleWidth * way.size / handWidth
    readonly property real fitHeight: handHeight * fit
    readonly property real slotX: consoleX + consoleWidth * way.x
    readonly property real overY: way.way === "behind" ? consoleY - fitHeight / 2 - 26 * unit
                                : way.way === "slot" ? consoleY + consoleHeight * way.y - fitHeight / 2 - 60 * unit
                                : way.way === "front" ? consoleY + consoleHeight * 1.02 - fitHeight * way.flat / 2
                                : way.way === "lid" ? consoleY + consoleHeight * way.y - 120 * unit
                                : consoleY + consoleHeight * way.y
    readonly property real inY: way.way === "behind" ? consoleY + fitHeight / 2 + consoleHeight * 0.06
                              : way.way === "slot" ? consoleY + consoleHeight * (way.y - way.rest) + fitHeight / 2
                              : way.way === "front" ? consoleY + consoleHeight * way.y - fitHeight * way.flat / 2
                              : consoleY + consoleHeight * way.y

    opacity: 1 - dim
    visible: out > 0 || put > 0

    // A soft light behind the console as it comes on.
    Canvas {
        id: glow
        anchors.centerIn: machine
        width: 860 * ritual.unit
        height: 620 * ritual.unit
        opacity: ritual.lit * (theme.dark ? 0.5 : 0.36)
        visible: opacity > 0
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.scale(1, height / width)
            const c = width / 2
            const light = ctx.createRadialGradient(c, c, 0, c, c, c)
            const tint = Qt.color(theme.accent)
            for (const [at, strength] of [[0, 1], [0.25, 0.72], [0.5, 0.32], [0.75, 0.08], [1, 0]])
                light.addColorStop(at, Qt.rgba(tint.r, tint.g, tint.b, strength))
            ctx.fillStyle = light
            ctx.fillRect(0, 0, width, width)
        }
        onWidthChanged: requestPaint()
        Connections { target: theme; function onChanged() { glow.requestPaint() } }
    }

    Rectangle {
        anchors.horizontalCenter: machine.horizontalCenter
        y: ritual.floorY - height / 2
        width: machine.width * ritual.look.footprint
        height: 18 * ritual.unit
        radius: height / 2
        color: "black"
        opacity: ritual.put * (theme.dark ? 0.6 : 0.28)
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 0.7; blurMax: 20 }
    }

    Image {
        id: machine
        z: ritual.way.way === "behind" ? 2 : 0
        x: ritual.consoleX
        y: ritual.consoleY + (1 - ritual.put) * 34 * ritual.unit
        width: ritual.consoleWidth
        height: ritual.consoleHeight
        opacity: ritual.put
        source: library.consoleArt(ritual.system, "open")
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        smooth: true
        mipmap: true
        // The nudge of something going home.
        transform: Translate { y: ritual.lit > 0 && ritual.lit < 1 ? Math.sin(ritual.lit * Math.PI) * 4 * ritual.unit : 0 }
    }

    // What comes out of the box. Cut off where the box hides it, then where the
    // console does.
    Item {
        id: view
        z: 1
        clip: true
        readonly property bool boxed: ritual.travel === 0
        x: boxed && !ritual.cartridge ? ritual.boxRight - ritual.unit : 0
        y: ritual.way.way === "front" && ritual.travel === 1 ? ritual.consoleY + ritual.consoleHeight * ritual.way.top : 0
        width: ritual.width - x
        height: boxed && ritual.cartridge ? ritual.boxTop + 3 * ritual.unit
              : ritual.way.way === "slot" && ritual.travel === 1 ? ritual.consoleY + ritual.consoleHeight * ritual.way.y
              : ritual.height - y

        Item {
            id: thing
            readonly property real aspect: ritual.cartridge ? cart.aspect : 1
            readonly property real blow: ritual.phase === "hold" && ritual.cartridge ? 1 : 0
            readonly property real along: ritual.travel
            readonly property real centreX: along > 0 ? ritual.mix(ritual.handX, ritual.slotX, along)
                                                      : ritual.mix(ritual.insideX, ritual.handX, ritual.out)
            readonly property real centreY: along > 0
                ? ritual.mix(ritual.mix(ritual.handY, ritual.overY, along) - Math.sin(along * Math.PI) * 46 * ritual.unit,
                             ritual.inY, ritual.enter)
                : ritual.mix(ritual.insideY, ritual.handY, ritual.out)
            readonly property real sideways: ritual.way.way === "edge" ? ritual.mix(1, ritual.way.thin / ritual.way.size, ritual.enter) : 1
            readonly property real flat: ritual.way.way === "lid" ? ritual.mix(1, ritual.way.flat, Math.max(ritual.enter, (along - 0.5) * 0.8))
                                       : ritual.way.way === "front" ? ritual.mix(1, ritual.way.flat, Math.max(0, along * 1.6 - 0.6)) : 1

            width: ritual.handWidth
            height: ritual.handHeight
            x: centreX - width / 2 - view.x
            y: centreY - height / 2 - view.y
            scale: ritual.mix(1, ritual.fit, along)
            rotation: ritual.cartridge ? Math.sin(along * Math.PI) * 7 + shiver : 0
            // A disc is gone once it's in: the slit takes it, or the lid closes.
            opacity: ritual.cartridge || ritual.way.way === "behind" ? 1 : 1 - ritual.lit
            transform: Scale { origin.x: thing.width / 2; origin.y: thing.height / 2; xScale: thing.sideways; yScale: thing.flat }

            property real shiver: 0
            SequentialAnimation on shiver {
                running: thing.blow > 0
                loops: Animation.Infinite
                NumberAnimation { to: 1.1; duration: 70 }
                NumberAnimation { to: -0.9; duration: 90 }
                NumberAnimation { to: 0; duration: 60 }
                onStopped: thing.shiver = 0
            }

            Cartridge {
                id: cart
                anchors.fill: parent
                visible: ritual.cartridge
                system: ritual.system
                art: ritual.art
                title: ritual.title
                hue: ritual.hue
                // Going in at the front, they're on the far side.
                contacts: ritual.way.way === "front" ? Math.max(0, 1 - thing.along * 2) : 1
            }
            PrintedDisc {
                anchors.fill: parent
                visible: !ritual.cartridge
                kind: ritual.look.disc || "silver"
                art: ritual.art
                hue: ritual.hue
                over: ritual.over
                light: ritual.light
            }
        }
    }

    // Whatever was in there.
    ParticleSystem {
        id: dust
        running: ritual.cartridge && ritual.busy
    }
    ImageParticle {
        z: 3
        system: dust
        source: "qrc:///particleresources/glowdot.png"
        color: theme.dark ? "#e9dfc8" : "#6b6250"
        colorVariation: 0.08
        alpha: 0.95
    }
    Emitter {
        system: dust
        x: ritual.handX - ritual.handWidth * 0.38
        y: ritual.handY + ritual.handHeight * 0.46
        width: ritual.handWidth * 0.76
        height: 4 * ritual.unit
        enabled: ritual.phase === "hold" && ritual.cartridge
        emitRate: 120
        lifeSpan: 1100
        lifeSpanVariation: 500
        size: 15 * ritual.unit
        sizeVariation: 9 * ritual.unit
        endSize: 2 * ritual.unit
        velocity: AngleDirection { angle: 35; angleVariation: 60; magnitude: 130 * ritual.unit; magnitudeVariation: 90 * ritual.unit }
        acceleration: PointDirection { y: 60 * ritual.unit; yVariation: 50 * ritual.unit }
    }
}
