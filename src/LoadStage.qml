import QtQuick
import QtQuick.Effects
import "show/shows.js" as Shows

// The console and what goes into it. Everything's seen by one camera, the one the
// console's pictures were taken with, so it all sits together: the pictures say
// where the camera was (show/shows.js), and what moves is worked out from that.
Item {
    id: stage
    property real unit: 1
    property string system: "snes"
    property string art: ""
    property string title: ""
    property int hue: 200
    property string discKind: "silver"
    // Whether to have the pictures in memory at all.
    property bool wanted: false

    // Where the box is, and where its contents come out of it.
    property real boxLeft: 0
    property real boxRight: 0
    property real boxTop: 0
    property real boxBottom: 0
    property real floorY: 688 * unit
    // The middle of the console.
    property real consoleMiddle: width / 2 + 300 * unit
    property real footprint: 0.9

    // How far along everything is, 0 to 1.
    property real out: 0        // of its box
    property real put: 0        // the console, stood there
    property real near: 0       // how nearly it's down, for its shadow
    property real flight: 0     // from your hand to over the console
    property real enter: 0      // from there, in
    property real press: 0      // and down, on the one that wants it
    property real lid: 0        // open
    property bool pressed: false    // the button that opens it, held down
    property real lit: 0        // switched on
    property real glowing: 0
    property real jolt: 0       // the console, shoved: 1 down by a whole nudge
    property real spin: 0       // turns
    property real spinning: 0   // how fast, as smear
    // Turning it over in your hand, in degrees, and a cartridge's shiver.
    property real over: 0
    property real shiver: 0
    property bool shut: false   // the lid's down on it for good

    readonly property var show: Shows.shows[system] || Shows.shows.snes
    readonly property bool cartridge: show.kind === "cart"
    readonly property bool ready: off.status === Image.Ready && on.status === Image.Ready
        && [seated, sheetPicture, frontPicture, lids, lightPicture, maskPicture].every(i => i.source == "" || i.status === Image.Ready)

    // Where the middle of what's in your hand is, and how big.
    readonly property real handX: cartridge ? (boxLeft + boxRight) / 2 : boxRight + discRadius + 16 * unit
    readonly property real handY: cartridge ? boxTop - handHeight / 2 - 14 * unit : (boxTop + boxBottom) / 2
    readonly property real handWidth: cartridge ? show.game.size[0] * handScale : discRadius * 2
    readonly property real handHeight: cartridge ? show.game.size[1] * handScale : discRadius * 2

    function mix(a, b, t) { return a + (b - a) * t }
    function picture(name) { return wanted ? "qrc:/show/" + system + "-" + name + ".webp" : "" }
    function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2] }

    // --- the camera

    readonly property real bodyWidth: Math.min(540 * unit, 372 * unit * show.body[2] * show.pane[2] / (show.body[3] * show.pane[3]))
    // The size of one on the camera's pane, a unit away from it.
    readonly property real focal: bodyWidth / (show.body[2] * show.pane[2] * 2)
    readonly property real paneWidth: show.pane[2] * 2 * focal
    readonly property real paneHeight: show.pane[3] * 2 * focal
    readonly property real paneX: consoleMiddle - (show.body[0] + show.body[2] / 2) * paneWidth
    readonly property real paneY: floorY - (whole && show.lid.foot ? show.lid.foot[lidFrame] : show.body[1] + show.body[3]) * paneHeight + jolt * 5 * unit
    readonly property real middleX: paneX + paneWidth / 2 - show.pane[0] * focal
    readonly property real middleY: paneY + paneHeight / 2 + show.pane[1] * focal

    // Where a point in the console's world is on screen, and how big one is there.
    function project(p) {
        const v = [p[0] - show.cam[0], p[1] - show.cam[1], p[2] - show.cam[2]], z = dot(v, show.fwd)
        return { x: middleX + dot(v, show.right) / z * focal, y: middleY - dot(v, show.up) / z * focal, scale: focal / z }
    }
    // And back: the point that's there on screen, that big.
    function unproject(x, y, scale) {
        const z = focal / scale, a = (x - middleX) / scale, b = -(y - middleY) / scale
        return [0, 1, 2].map(i => show.cam[i] + show.fwd[i] * z + show.right[i] * a + show.up[i] * b)
    }

    // --- the console

    Canvas {
        id: glow
        x: stage.paneX + (stage.show.body[0] + stage.show.body[2] / 2) * stage.paneWidth - width / 2
        y: stage.floorY - stage.show.body[3] * stage.paneHeight / 2 - height / 2
        width: 980 * stage.unit
        height: 720 * stage.unit
        opacity: stage.glowing * (theme.dark ? 0.42 : 0.3)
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
        x: stage.paneX + (stage.show.body[0] + stage.show.body[2] / 2) * stage.paneWidth - width / 2
        y: stage.floorY - height / 2
        width: stage.bodyWidth * stage.footprint
        height: 20 * stage.unit
        radius: height / 2
        color: "black"
        opacity: stage.near * (theme.dark ? 0.62 : 0.3)
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 0.8; blurMax: 24 }
    }

    component Plate: Image {
        x: stage.paneX
        y: stage.paneY
        width: stage.paneWidth
        height: stage.paneHeight
        asynchronous: true
        smooth: true
        mipmap: true
    }
    // Where the lid's pictures are of the whole console, they stand in for it.
    readonly property bool whole: !!show.lid && !!show.lid.whole && lid > 0
    Plate { id: off; source: stage.picture("off"); opacity: stage.put; visible: !stage.whole }
    Plate { source: stage.show.press ? stage.picture("press") : ""; opacity: stage.put; visible: stage.pressed && source != "" }
    // The same with the game's shadow on it.
    Plate { id: seated; source: stage.show.casts ? stage.picture("in") : ""; opacity: stage.enter * stage.put; visible: opacity > 0 }

    // The lid on its way: pictures of all that moves, over the rest.
    Image { id: lids; visible: false; asynchronous: true; mipmap: true; source: stage.show.lid ? stage.picture("lid") : "" }
    Image { id: lightPicture; visible: false; asynchronous: true; source: stage.show.lid && stage.show.disc ? stage.picture("light") : "" }
    Image { id: maskPicture; visible: false; asynchronous: true; source: stage.show.lid && stage.show.lid.mask ? stage.picture("mask") : "" }
    readonly property int lidFrame: show.lid ? Math.round(lid * (show.lid.n - 1)) : 0
    readonly property var lidCell: {
        if (!show.lid)
            return Qt.vector4d(0, 0, 1, 1)
        const i = lidFrame
        return Qt.vector4d(i % show.lid.cols / show.lid.cols, Math.floor(i / show.lid.cols) / show.lid.rows, 1 / show.lid.cols, 1 / show.lid.rows)
    }
    ShaderEffect {
        visible: !!stage.show.lid && stage.lid > 0
        readonly property var part: stage.show.lid ? stage.show.lid.pane : [0, 0, 1, 1]
        x: stage.middleX + (part[0] - part[2]) * stage.focal
        y: stage.middleY - (part[1] + part[3]) * stage.focal
        width: part[2] * 2 * stage.focal
        height: part[3] * 2 * stage.focal
        property var sheet: lids
        property vector4d cell: stage.lidCell
        property vector2d soft: stage.whole ? Qt.vector2d(0.0001, 0.0001) : stage.show.ride ? Qt.vector2d(0.02, 0.01) : Qt.vector2d(0.1, 0.05)
        fragmentShader: "qrc:/shaders/frame.frag.qsb"
    }
    Plate { id: on; source: stage.picture("on"); opacity: stage.lit; visible: opacity > 0 }

    // The shadow of a disc coming down.
    Rectangle {
        readonly property var seat: stage.show.disc || [0, 0, 0, 1]
        readonly property var under: stage.project([seat[0], seat[1] + 0.7, seat[2]])
        readonly property real near: stage.cartridge || stage.show.discU ? 0 : stage.enter
        visible: opacity > 0 && !stage.shut
        width: seat[3] * 2.15 * under.scale
        height: width * -stage.show.fwd[1]
        x: under.x - width / 2 + (1 - near) * 34 * stage.unit
        y: under.y - height / 2
        radius: height / 2
        color: "black"
        opacity: near < 1 ? 0.42 * near * near * (1 - Math.pow(near, 14)) : 0
        layer.enabled: true
        layer.effect: MultiEffect { blurEnabled: true; blur: 0.35 + 0.65 * (1 - parent.near); blurMax: 48 }
    }

    // --- what goes in. In its box it's cut off where the box hides it.

    Item {
        id: view
        readonly property bool boxed: stage.flight === 0
        clip: boxed
        x: boxed && !stage.cartridge ? stage.boxRight - stage.unit : 0
        width: stage.width - x
        height: boxed && stage.cartridge ? stage.boxTop + 3 * stage.unit : stage.height

        ShaderEffect {
            id: cart
            visible: stage.cartridge && stage.out > 0 && (stage.enter < 1 || !!stage.show.casts || (!!stage.show.lid && !!stage.show.lid.mask))
            readonly property var game: stage.show.game || ({ n: 1, cols: 1, rows: 1, half: [1, 1], quads: [[[0, 0], [1, 0], [1, 1], [0, 1]]] })
            // Over the console, and on its way into it.
            readonly property var there: {
                const s = stage.show
                const slot = s.slot || s.seat
                return slot ? stage.project([0, 1, 2].map(i => stage.mix(stage.mix(s.from[i], slot[i], stage.enter), s.seat[i], stage.press))) : { x: 0, y: 0, scale: 1 }
            }
            readonly property real inX: stage.handX
            readonly property real inY: stage.mix(stage.boxTop + stage.handHeight / 2 + 6 * stage.unit, stage.handY, stage.out)
            readonly property real middleX: stage.mix(inX, there.x, stage.flight)
            // Up first, then over, so it clears the console.
            readonly property real middleY: stage.mix(inY, there.y, 1 - Math.pow(1 - stage.flight, 2.2)) - Math.sin(stage.flight * Math.PI) * 58 * stage.unit
            readonly property real size: stage.mix(stage.handScale, there.scale, stage.flight)
            width: game.half[0] * 2 * size
            height: game.half[1] * 2 * size
            x: middleX - width / 2 - view.x
            y: middleY - height / 2
            rotation: Math.sin(stage.flight * Math.PI) * 5 + stage.shiver

            // One that turns right round moves too far between poses to blend them.
            // (Held, it can be tipped to and fro as well.)
            readonly property bool turns: !!game.whole
            readonly property real pose: turns ? Math.round((stage.flight > 0 ? stage.flight : stage.over / 180) * (game.n - 1)) : stage.flight * (game.n - 1)
            readonly property int poseA: Math.min(Math.floor(pose), game.n - 1)
            readonly property int poseB: Math.min(poseA + 1, game.n - 1)
            function cellOf(i) { return Qt.vector4d(i % game.cols / game.cols, Math.floor(i / game.cols) / game.rows, 1 / game.cols, 1 / game.rows) }
            readonly property var corner: game.quads[poseA].map((c, i) => [0, 1].map(k => stage.mix(c[k], game.quads[poseB][i][k], pose - poseA)))
            // The label's square, seen at an angle, taken back to a square.
            readonly property var rows: {
                const [a, b, c, d] = corner
                const sx = a[0] - b[0] + c[0] - d[0], sy = a[1] - b[1] + c[1] - d[1]
                const ex = b[0] - c[0], ey = b[1] - c[1], fx = d[0] - c[0], fy = d[1] - c[1]
                const det = ex * fy - fx * ey || 1e-9, g = (sx * fy - fx * sy) / det, h = (ex * sy - sx * ey) / det
                const m = [b[0] - a[0] + g * b[0], d[0] - a[0] + h * d[0], a[0], b[1] - a[1] + g * b[1], d[1] - a[1] + h * d[1], a[1], g, h, 1]
                return [[m[4] - m[5] * m[7], m[2] * m[7] - m[1], m[1] * m[5] - m[2] * m[4]],
                        [m[5] * m[6] - m[3], m[0] - m[2] * m[6], m[2] * m[3] - m[0] * m[5]],
                        [m[3] * m[7] - m[4] * m[6], m[1] * m[6] - m[0] * m[7], m[0] * m[4] - m[1] * m[3]]]
            }
            property real blend: pose - poseA
            property real faced: (corner[1][0] - corner[0][0]) * (corner[3][1] - corner[0][1]) - (corner[1][1] - corner[0][1]) * (corner[3][0] - corner[0][0]) > 0.004 ? 1 : 0
            property real hide: stage.flight >= (stage.show.late ? 1 : 0.6) ? 1 : 0
            // In the dark in there, and darker as it's shut in.
            property real shade: stage.show.lid && stage.show.lid.mask ? 1 - (0.45 + 0.2 * (1 - stage.lid)) * stage.press - 0.15 * Math.max(0, stage.enter - 0.7) / 0.3 : 1
            property real masked: stage.show.lid && stage.show.lid.mask && stage.press >= 1 ? 1 : 0
            property vector4d cellM: stage.lidCell
            // Printed on a disc, not a label.
            property real rounded: game.round ? 1 : 0
            // From here to the part of the picture the lid moves in.
            property vector4d over: {
                const p = stage.show.lid ? stage.show.lid.pane : [0, 0, 1, 1], w = p[2] * 2 * stage.focal, h = p[3] * 2 * stage.focal
                return Qt.vector4d((middleX - width / 2 - stage.middleX - (p[0] - p[2]) * stage.focal) / w, (middleY - height / 2 - stage.middleY + (p[1] + p[3]) * stage.focal) / h, width / w, height / h)
            }
            property vector4d cellA: cellOf(poseA)
            property vector4d cellB: cellOf(poseB)
            property vector4d front: Qt.vector4d((middleX - width / 2 - stage.paneX) / stage.paneWidth, (middleY - height / 2 - stage.paneY) / stage.paneHeight,
                                                  width / stage.paneWidth, height / stage.paneHeight)
            property vector4d across: Qt.vector4d(rows[0][0], rows[0][1], rows[0][2], 0)
            property vector4d down: Qt.vector4d(rows[1][0], rows[1][1], rows[1][2], 0)
            property vector4d away: Qt.vector4d(rows[2][0], rows[2][1], rows[2][2], 0)
            property var sheet: sheetPicture
            property var label: labelPicture
            property var mask: frontPicture
            property var lidMask: maskPicture.source == "" ? frontPicture : maskPicture
            fragmentShader: "qrc:/shaders/cartridge.frag.qsb"
        }

        ShaderEffect {
            id: disc
            visible: !stage.cartridge && stage.out > 0 && !stage.shut && !(stage.show.kind === "slot" && stage.enter >= 1)
            // As far as it can be from its box to the console, and no further.
            x: -view.x + stage.boxLeft
            y: stage.boxTop - 260 * stage.unit
            width: stage.width - stage.boxLeft
            height: stage.floorY - y
            readonly property var seat: stage.show.disc || [0, 0, 0, 6]
            readonly property var place: {
                const s = stage.show, f = s.discFrom || [0, 9.5, 0.8]
                // A tray takes it along.
                const t = s.lid ? stage.lidFrame / (s.lid.n - 1) : 0, ride = s.ride ? s.ride.map(v => v * t * t * (3 - 2 * t)) : [0, 0, 0]
                const home = [0, 1, 2].map(i => seat[i] + ride[i]), above = home.map((v, i) => v + f[i])
                const hand = stage.unproject(stage.mix(stage.boxRight - stage.discRadius * 1.05, stage.handX, stage.out), stage.handY, stage.discRadius / seat[3])
                const lift = Math.sin(stage.flight * Math.PI) * 2.2
                const over = [0, 1, 2].map(i => stage.mix(hand[i], above[i], stage.flight) + stage.show.up[i] * lift)
                return over.map((v, i) => stage.mix(v, home[i], stage.enter))
            }
            // Facing you in your hand; lying flat by the time it's over the console.
            readonly property var axes: {
                const s = stage.show, t = Math.max(0, Math.min(1, (stage.flight - 0.15) / 0.85)), k = t * t * (3 - 2 * t)
                const flip = stage.over * Math.PI / 180
                const unit = a => { const l = Math.hypot(a[0], a[1], a[2]); return a.map(x => x / l) }
                const v = unit(s.up.map((x, i) => stage.mix(x, (s.discV || [0, 0, -1])[i], k)))
                const w = s.right.map((x, i) => stage.mix(x, (s.discU || [1, 0, 0])[i], k)), lean = stage.dot(w, v)
                const u = unit(w.map((x, i) => x - v[i] * lean))
                const n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
                return { u: u.map((x, i) => x * Math.cos(flip) - n[i] * Math.sin(flip)), v: v }
            }
            function wide(v) { return Qt.vector4d(v[0], v[1], v[2], 0) }
            property real radius: seat[3]
            property real black: stage.discKind === "black" ? 1 : 0
            property real printed: stage.art !== "" ? 1 : 0
            property real turn: stage.spin * Math.PI * 2
            property real blur: stage.spinning
            property real seated: stage.show.lid ? Math.max(0, Math.min(1, (stage.enter - 0.8) / 0.2)) : 0
            // A slot has no pictures of the light in it, only of what's in front.
            property real hide: stage.show.kind === "slot" && stage.flight >= 1 ? 1 : 0
            property vector4d ahead: Qt.vector4d((stage.boxLeft - stage.paneX) / stage.paneWidth, (y - stage.paneY) / stage.paneHeight, width / stage.paneWidth, height / stage.paneHeight)
            property real unlit: 0
            property vector4d pane: Qt.vector4d((stage.boxLeft - stage.middleX) / stage.focal, (stage.middleY - y) / stage.focal, width / stage.focal, -height / stage.focal)
            property vector4d well: {
                const p = stage.show.lid ? stage.show.lid.pane : [0, 0, 1, 1]
                return Qt.vector4d(0.5 - p[0] / p[2] / 2, 0.5 + p[1] / p[3] / 2, 0.5 / p[2], -0.5 / p[3])
            }
            property vector4d cell: stage.lidCell
            property vector4d eyeAt: wide(stage.show.cam)
            property vector4d eyeRight: wide(stage.show.right)
            property vector4d eyeUp: wide(stage.show.up)
            property vector4d eyeFwd: wide(stage.show.fwd)
            property vector4d centre: wide(place)
            property vector4d axisU: wide(axes.u)
            property vector4d axisV: wide(axes.v)
            property color tint: Qt.hsla(stage.hue / 360, 0.34, 0.62, 1)
            property var printing: discPrint
            property var light: lightPicture.source == "" ? discPrint : lightPicture
            property var mask: frontPicture.source == "" ? discPrint : frontPicture
            fragmentShader: "qrc:/shaders/disc.frag.qsb"
        }
    }

    // (A DS card's so small that filling the box with it would look absurd.)
    readonly property real handScale: Math.min(show.hand ? project(show.from).scale * show.hand : 1e9, (boxRight - boxLeft) * 0.86 / (show.game ? show.game.size[0] : 1), 215 * unit / (show.game ? show.game.size[1] : 1))
    readonly property real discRadius: Math.min((boxBottom - boxTop) * 0.46, (boxRight - boxLeft) * 0.44, 150 * unit) * (show.disc ? show.disc[3] / 6 : 1)

    // --- what's printed, and the sheets it all comes from

    Image { id: sheetPicture; visible: false; asynchronous: true; mipmap: true; source: stage.cartridge ? stage.picture("game") : "" }
    Image { id: frontPicture; visible: false; asynchronous: true; source: stage.show.front ? stage.picture("front") : "" }
    Image {
        id: discPrint
        visible: false
        asynchronous: true
        mipmap: true
        // Square, from the middle of the cover.
        source: stage.wanted && !stage.cartridge && stage.art !== "" ? "file://" + stage.art : ""
        sourceSize.height: 760
        layer.enabled: true
        layer.mipmap: true
        layer.smooth: true
        width: 640
        height: 640
        fillMode: Image.PreserveAspectCrop
    }
    Item {
        id: labelFace
        width: 512
        height: Math.round(512 / (stage.show.game ? stage.show.game.label : 1))
        Rectangle { anchors.fill: parent; color: Qt.hsla(stage.hue / 360, 0.3, 0.86, 1) }
        Text {
            visible: cover.status !== Image.Ready
            anchors.fill: parent
            anchors.margins: parent.width * 0.06
            text: stage.title
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: Qt.hsla(stage.hue / 360, 0.34, 0.2, 1)
            font.family: "Noto Serif"
            font.pixelSize: 52
        }
        Image {
            id: cover
            anchors.fill: parent
            source: stage.wanted && stage.cartridge && stage.art !== "" ? "file://" + stage.art : ""
            sourceSize.height: 760
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }
    }
    ShaderEffectSource {
        id: labelPicture
        visible: false
        sourceItem: labelFace
        hideSource: true
        mipmap: true
        smooth: true
        width: labelFace.width
        height: labelFace.height
    }
}
