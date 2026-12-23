import QtQuick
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
    property RoomLight light
    property string system: "snes"
    property string art: ""
    property string title: ""
    property int hue: 200
    property bool sealed: false
    // Whether confirm is still down.
    property bool held: false
    // Where the boxes stand.
    property real floorY: 688 * unit
    // Across from the left, where the box stands on its shelf.
    property real spot: 869 * unit
    // Where the console's kept: the middle of its foot.
    property point cubby: Qt.point(0, 0)
    // How far right the console reaches.
    readonly property real consoleRight: stage.consoleMiddle + stage.bodyWidth / 2

    // "", opening, wrap, hold, going, leaving
    property string phase: ""
    readonly property bool busy: phase !== ""

    // How far along each part is, 0 to 1.
    property real show: 0
    property real hop: 0
    property real out: 0
    property real dim: 0
    property real over: 0
    // Once it's out of the box, everything else follows one clock, in milliseconds.
    property real clock: 0
    // Whether the pictures are in memory. Not while a game's running.
    property bool loaded: false

    // The drawer should fade now.
    signal leaving()
    signal launch()

    // How far the box steps aside, and how small it stands there.
    readonly property real boxShift: 372 * unit
    readonly property real boxScale: 0.82
    // Held up close while its wrap comes off, about as big as there's room for.
    property real near: 0
    readonly property real nearScale: card ? Math.max(boxScale, Math.min(1.5, 520 * unit / card.boxHeight, 500 * unit / card.boxWidth)) : boxScale
    readonly property real shownScale: mix(boxScale, nearScale, near)
    readonly property real shownShift: mix(boxShift, 40 * unit, near)

    readonly property var look: library.look(system)
    readonly property bool cartridge: stage.cartridge && stage.show.way !== "umd"

    // When everything happens, in milliseconds from letting go. Cues are what's heard,
    // and felt: how strongly, low and high, and for how long.
    readonly property var plans: ({
        cart: { flight: [120, 1150], enter: [1330, 2230], seat: 2170, power: 2820, leave: 3650, end: 4250,
            cues: [[1370, "scrape", 0, 0.12, 260], [2170, "insert", 0.8, 0.45, 90]] },
        small: { flight: [120, 1150], enter: [1330, 2230], seat: 2170, power: 2820, leave: 3650, end: 4250,
            cues: [[1370, "scrape", 0, 0.12, 260], [2170, "click", 0.25, 0.5, 45]] },
        lid: { open: [580, 1220], flight: [800, 1800], enter: [1850, 2430], seat: 2400, close: [2720, 3260], shut: 3230, power: 3660, leave: 4250, end: 4800,
            cues: [[580, "lidopen", 0.1, 0.3, 40], [2400, "spindle", 0.25, 0.5, 45], [3230, "lidshut", 0.7, 0.35, 80], [3410, "spinup", 0, 0, 0]] },
        nes: { open: [440, 980], flight: [420, 1440], enter: [1560, 2320], seat: 2660, press: [2500, 2680], close: [2940, 3380], shut: 3350, power: 3760, leave: 4390, end: 4990,
            cues: [[440, "lidopen", 0.1, 0.3, 40], [1640, "scrape", 0, 0.14, 300], [2650, "insert", 0.8, 0.45, 90], [3350, "lidshut", 0.5, 0.35, 70]] },
        nds: { flight: [120, 1150], enter: [1330, 2130], seat: 2080, open: [2360, 3560], power: 3640, leave: 4400, end: 5000,
            cues: [[1360, "scrape", 0, 0.1, 200], [2080, "click", 0.25, 0.5, 45], [2900, "lidopen", 0.3, 0.25, 50], [3480, "click", 0.2, 0.4, 35]] },
        umd: { open: [420, 720], flight: [360, 1390], enter: [1510, 2210], seat: 2180, close: [2490, 2730], shut: 2720, power: 3170, leave: 3940, end: 4540,
            cues: [[420, "click", 0.1, 0.3, 30], [1560, "scrape", 0, 0.1, 200], [2180, "spindle", 0.2, 0.4, 40], [2720, "click", 0.4, 0.5, 50], [2890, "spinup", 0, 0, 0]] },
        tray: { open: [420, 1300], flight: [860, 1840], enter: [1890, 2290], seat: 2270, close: [2540, 3420], shut: 3410, power: 3700, leave: 4370, end: 4950,
            cues: [[420, "tray", 0.12, 0.05, 850], [2270, "spindle", 0.2, 0.45, 45], [2540, "tray", 0.12, 0.05, 850], [3410, "lidshut", 0.4, 0.25, 60], [3560, "spinup", 0, 0, 0]] },
        slot: { flight: [120, 1200], enter: [1340, 2660], seat: 2600, power: 2720, leave: 3750, end: 4350,
            cues: [[1400, "scrape", 0, 0.1, 160], [1900, "pull", 0.18, 0.08, 620], [2640, "spindle", 0.3, 0.45, 50], [2860, "spinup", 0, 0, 0]] }
    })
    readonly property var plan: plans[stage.show.way] || (stage.show.kind === "cart" ? stage.show.casts ? plans.cart : plans.small : plans[stage.show.kind])

    function mix(a, b, t) { return a + (b - a) * t }
    function span(when, from, to) { return Math.max(0, Math.min(1, (when - from) / (to - from))) }
    function part(range) { return range ? span(clock, range[0], range[1]) : 0 }
    function smooth(t) { return t * t * (3 - 2 * t) }
    function smoother(t) { return t * t * t * (t * (t * 6 - 15) + 10) }
    // A cartridge going home: down to the contacts, a push, and in.
    function push(t) {
        return t < 0.5 ? 0.80 * smooth(t / 0.5) : t < 0.84 ? 0.80 + 0.08 * smooth((t - 0.5) / 0.34) : 0.88 + 0.12 * Math.pow((t - 0.84) / 0.16, 2)
    }
    // A disc into a slot: by hand until it's taken from you, then steadily away.
    function pull(t) {
        return t < 0.34 ? 0.42 * smooth(t / 0.34) : t < 0.44 ? 0.42 + 0.01 * (t - 0.34) / 0.1 : 0.43 + 0.57 * smooth((t - 0.44) / 0.56)
    }
    // Something shoved and coming to rest.
    function knock(at, size) {
        const t = clock - at
        return t < 0 || t > 420 ? 0 : size * Math.exp(-t / 90) * Math.sin(t / 26)
    }

    function start(game, isSealed) {
        stopAll()
        system = game.system
        art = game.art
        title = game.title
        hue = game.hue
        sealed = isSealed
        opened = false
        out = 0; dim = 0; over = 0; clock = 0; turning = 0
        loaded = true
        phase = "opening"
        opening.restart()
    }

    // Straight to the game.
    function skip() {
        if (phase === "" || away.running || clock >= plan.leave)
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
        loaded = false
        out = 0; dim = 0; over = 0; clock = 0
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
            go()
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
        go()
    }

    function go() {
        phase = "going"
        // The pictures have nearly always arrived by now. If not, it waits in your hand.
        if (stage.ready)
            going.restart()
    }
    Connections {
        target: stage
        function onReadyChanged() { if (stage.ready && ritual.phase === "going" && !going.running) going.restart() }
    }

    // What's heard and felt along the way.
    property real heard: 0
    onClockChanged: {
        if (!going.running)
            return
        const was = heard
        heard = clock
        const passed = at => was < at && clock >= at
        for (const [at, sound, low, high, length] of plan.cues) {
            if (!passed(at))
                continue
            sounds.play(sound)
            if (length > 0)
                gamepad.rumble(low, high, length)
        }
        if (passed(plan.power)) {
            sounds.play("switch")
            gamepad.rumble(0, 0.4, 30)
            // Switched on: there's no taking it back now.
            phase = "leaving"
        }
        if (passed(plan.leave)) ritual.leaving()
    }

    // Breath through the pad, while it lasts.
    Timer {
        running: ritual.phase === "hold" && ritual.cartridge
        interval: 110
        repeat: true
        triggeredOnStart: true
        onTriggered: gamepad.rumble(0.1, 0.16 + Math.random() * 0.14, 160)
    }
    // The light runs round it as you turn it in your fingers.
    NumberAnimation on turning {
        running: ritual.phase === "hold" && !ritual.cartridge
        from: 0; to: 1
        duration: 5200
        loops: Animation.Infinite
    }
    property real turning: 0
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
        ScriptAction { script: ritual.heard = 0 }
        NumberAnimation { target: ritual; property: "clock"; from: 0; to: ritual.plan.end; duration: ritual.plan.end }
        ScriptAction { script: { ritual.loaded = false; ritual.launch() } }
    }

    SequentialAnimation {
        id: away
        NumberAnimation { target: ritual; property: "dim"; to: 1; duration: 200; easing.type: Easing.OutQuad }
        // Long enough for the drawer's own fade, and the music's.
        PauseAnimation { duration: 220 }
        ScriptAction { script: { ritual.loaded = false; ritual.launch() } }
    }

    ParallelAnimation {
        id: back
        ScriptAction { script: if (ritual.film) ritual.film.clear() }
        NumberAnimation { target: ritual.card; property: "filmShown"; to: 1; duration: 260 }
        NumberAnimation { target: ritual; property: "near"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
        // Back the way it came, only quicker.
        SequentialAnimation {
            NumberAnimation { target: ritual; property: "clock"; to: 0; duration: Math.min(620, ritual.clock * 0.4); easing.type: Easing.InOutQuad }
            NumberAnimation { target: ritual; property: "out"; to: 0; duration: 240; easing.type: Easing.InOutCubic }
            NumberAnimation { target: ritual; property: "show"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
        }
        NumberAnimation { target: ritual; properties: "over,dim"; to: 0; duration: 240 }
    }
    SequentialAnimation {
        id: settle
        PauseAnimation { duration: 160 }
        NumberAnimation { target: ritual; property: "show"; to: 0; duration: 520; easing.type: Easing.OutCubic }
    }

    // --- where everything is

    readonly property real boxHeight: (card ? card.boxHeight : 300 * unit) * boxScale
    readonly property real boxWidth: (card ? card.frontShown + card.spineShown : 300 * unit) * boxScale
    readonly property real boxCentre: spot - boxShift

    // It fades as one picture. Faded a piece at a time, whatever's inside a console
    // would show through it.
    opacity: 1 - (dim > 0 ? dim : smooth(span(clock, plan.leave + 80, plan.end - 60)))
    layer.enabled: visible && opacity < 1
    visible: (out > 0 || clock > 0) && opacity > 0

    // The console, on its way from its cubbyhole to the shelf, while what's in the box slides out.
    // It goes back the same way. In its cubby it's showing off, screen and all; in your hands
    // it's switched off, and it's that picture the rest carries on from.
    Item {
        id: carried
        readonly property real way: ritual.smoother(Math.min(1, ritual.out))
        readonly property real size: ritual.mix(Math.min(164, ritual.look.consoleWidth * 0.58) * ritual.unit, stage.bodyWidth, way)
        visible: ritual.out > 0 && stage.put < 1
        readonly property real tall: shown.implicitHeight / Math.max(1, shown.implicitWidth)
        readonly property real off: resting.status === Image.Ready ? ritual.smooth(ritual.span(way, 0.02, 0.3)) : 0
        // In its cubby it's fitted into a space, so the tall ones are narrower.
        width: Math.min(size, ritual.mix(101 * ritual.unit / Math.max(0.01, tall), 9999, way * way))
        height: width * tall
        x: ritual.mix(ritual.cubby.x, stage.consoleMiddle, way) - width / 2
        y: ritual.mix(ritual.cubby.y, ritual.floorY, way) - height - Math.sin(way * Math.PI) * 60 * ritual.unit
        rotation: Math.sin(way * Math.PI) * 2.5
        // Room for all of the second picture, which goes past the console's edges.
        Item {
            id: inHands
            x: -carried.width / 2
            y: -carried.height / 2
            width: carried.width * 2
            height: carried.height * 2
            Image {
                id: shown
                x: carried.width / 2
                y: carried.height / 2
                width: carried.width
                height: carried.height
                source: ritual.loaded ? library.consoleArt(ritual.system) : ""
                sourceSize.width: Math.ceil(540 * ritual.unit)
                opacity: 1 - ritual.span(carried.off, 0.7, 1)
                smooth: true
                mipmap: true
            }
            Image {
                id: resting
                readonly property var body: stage.show.body
                source: stage.picture("off")
                asynchronous: true
                opacity: carried.off
                width: carried.width / body[2]
                height: width * stage.paneHeight / stage.paneWidth
                x: carried.width / 2 - body[0] * width
                y: carried.height * 1.5 - (body[1] + body[3]) * height
                smooth: true
                mipmap: true
            }
            layer.enabled: carried.visible
            layer.effect: ShaderEffect {
                // By the time it's down, just as it's lit from there on.
                readonly property vector4d there: (ritual.light ? ritual.light.on(ritual.mix(700, stage.consoleMiddle / ritual.unit, carried.way)) : Qt.vector4d(1, 1, 1, 1)).times(1 - carried.way).plus(Qt.vector4d(1, 1, 1, 1).times(carried.way))
                property vector4d near: there
                property vector4d far: there
                fragmentShader: "qrc:/shaders/lit.frag.qsb"
            }
        }
    }

    LoadStage {
        id: stage
        anchors.fill: parent
        unit: ritual.unit
        wanted: ritual.loaded
        system: ritual.system
        art: ritual.art
        title: ritual.title
        hue: ritual.hue
        discKind: ritual.look.disc || "silver"
        footprint: ritual.look.footprint
        floorY: ritual.floorY
        consoleMiddle: ritual.spot + 126 * ritual.unit
        boxLeft: ritual.boxCentre - ritual.boxWidth / 2 + (stage.cartridge && ritual.card ? ritual.card.spineShown * ritual.boxScale : 0)
        boxRight: ritual.boxCentre + ritual.boxWidth / 2
        boxTop: ritual.floorY - ritual.boxHeight
        boxBottom: ritual.floorY

        out: ritual.out
        // It has come over from its cubbyhole by then, and stands just where it was carried to.
        put: ritual.clock > 0 ? 1 : 0
        near: ritual.clock > 0 ? 1 : ritual.span(carried.way, 0.75, 1)
        flight: ritual.smoother(ritual.part(ritual.plan.flight))
        enter: {
            const t = ritual.part(ritual.plan.enter)
            return ritual.plan === ritual.plans.nes ? ritual.smooth(t) : show.kind === "slot" ? ritual.pull(t) : stage.cartridge ? ritual.push(t) : t * t * (1.9 - 0.9 * t)
        }
        press: Math.pow(ritual.part(ritual.plan.press), 1.7)
        lid: {
            const p = ritual.plan
            if (!p.open)
                return 0
            const open = ritual.part(p.open), close = ritual.part(p.close)
            // Some have their coming and going in their pictures already.
            if (stage.show.lid && stage.show.lid.eased)
                return open * (1 - close)
            // Up on its spring, over a touch and back; down gently, and then it falls.
            const up = 1 - Math.pow(1 - open, 3) * Math.cos(open * 4.2)
            return Math.min(1, up) * (1 - (0.35 * close + 0.65 * close * close * close))
        }
        shut: !!ritual.plan.shut && ritual.clock >= ritual.plan.shut
        pressed: !!ritual.plan.open && ritual.clock > ritual.plan.open[0] - 170 && ritual.clock < ritual.plan.open[0]
        lit: ritual.span(ritual.clock, ritual.plan.power, ritual.plan.power + 90)
        glowing: ritual.smooth(ritual.span(ritual.clock, ritual.plan.power, ritual.plan.power + 500))
        jolt: ritual.knock(ritual.plan.seat, stage.cartridge && show.casts ? 1 : ritual.plan.press ? 0.6 : 0.25) + (ritual.plan.shut ? ritual.knock(ritual.plan.shut, 0.6) : 0) + ritual.knock(ritual.plan.power, 0.18)
        spin: ritual.turning + (ritual.plan.shut && !stage.show.discU ? 0.06 * ritual.smooth(ritual.span(ritual.clock, ritual.plan.seat - 60, ritual.plan.seat + 420)) : 0)
        over: ritual.over

        SequentialAnimation on shiver {
            running: ritual.phase === "hold" && ritual.cartridge
            loops: Animation.Infinite
            NumberAnimation { to: 1.1; duration: 70 }
            NumberAnimation { to: -0.9; duration: 90 }
            NumberAnimation { to: 0; duration: 60 }
            onStopped: stage.shiver = 0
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
        x: stage.handX - stage.handWidth * 0.38
        y: stage.handY + stage.handHeight * 0.46
        width: stage.handWidth * 0.76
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
