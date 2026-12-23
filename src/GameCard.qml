import QtQuick
import QtQuick.Effects
import Nook

// One game, as the box it came in: a front and a spine meeting at a corner,
// turned a little away from you, standing on the shelf. The selected game turns
// toward you and sways slightly, but it stays standing: a box on a shelf doesn't
// float. Everything about its look comes from its own artwork.
Item {
    id: card

    required property int index
    required property string title
    required property string system
    required property string systemLabel
    required property string path
    required property string art
    required property var lastPlayed
    required property int hue
    required property int discs
    required property bool sealed
    required property bool favourite

    // Another game is in your hand, so this one steps back.
    property bool receded: false
    property real recededTo: 0.12
    // Being loaded: how far it has stepped aside for that (0 to 1), how far off the
    // shelf it is, and how much of its wrap has come away.
    property real show: 0
    property real hop: 0
    // The film being pulled off, while it is, and how much of the still film shows.
    readonly property alias film: pulled
    property real filmShown: 1
    onPathChanged: filmShown = 1
    property real shift: 300 * unit
    property real shownScale: 0.7
    // Being turned over: at 0.5 it's edge on, and from there its card takes over.
    property real flip: 0
    // The last place on the left, and how far past it this has gone, in games. The next one
    // comes to stand there, in front of what's left of this.
    readonly property real lastSpot: 869 - 358
    readonly property real gone: Math.max(0, (lastSpot - place) / 358)
    z: show > 0 || flip > 0 ? 2 : gone > 0.001 ? 0.5 : 1

    property real unit: 1
    property bool reducedMotion: false
    // The room's light, and how far across the room this stands.
    property RoomLight light
    property real place: 869
    readonly property bool isCurrent: ListView.isCurrentItem
    readonly property bool hasArt: art !== "" && artImage.status === Image.Ready

    signal activated()
    signal picked()
    signal heldDown()
    signal turnedOver()

    // How each kind of box is made: deep cardboard for cartridges, a slim jewel
    // case for PS1, keep cases for the disc systems. Cardboard takes the light
    // softly; plastic shines.
    readonly property var look: library.look(system)
    // The tall Super Famicom boxes are as deep as the wide ones, on a narrower front.
    readonly property real thickness: look.thickness * (system === "snes" && aspect < 1 ? 1.7 : 1)
    readonly property real gloss: look.gloss

    readonly property real aspect: hasArt && artImage.implicitHeight > 0
                                   ? artImage.implicitWidth / artImage.implicitHeight : drawn.aspect
    readonly property real fitHeight: Math.min(height * 0.97, width * 0.88 / aspect)
    readonly property real boxWidth: fitHeight * aspect
    readonly property real boxHeight: fitHeight
    readonly property real depth: boxWidth * thickness

    // Never opened, so still in its film: thin and tight on cardboard, crisper and
    // folded round a plastic case. Each game's creases are its own, and stay put.
    readonly property bool cardboard: look.form === "cart-box" || look.form === "small-box"
    readonly property real filmSeed: {
        let sum = 7
        for (let i = 0; i < title.length; ++i)
            sum = (sum * 31 + title.charCodeAt(i)) % 9973
        return sum / 100
    }
    component Film: ShaderEffect {
        property var source
        property real amount: card.filmShown
        property real angle: card.radians
        property real side: 0
        property real tight: card.cardboard ? 1 : 0
        property real seed: card.filmSeed
        property size face: Qt.size(width / Math.max(1, height), 1)
        fragmentShader: "qrc:/shaders/film.frag.qsb"
    }
    Component { id: frontFilm; Film {} }
    Component { id: sideFilm; Film { side: 1 } }

    // Turned away by this many degrees, enough to read its side; the selected one
    // faces you more.
    property real turn: isCurrent ? 25 : 32
    Behavior on turn { enabled: !card.reducedMotion; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

    // The others stand a little further back on the shelf.
    property real back: isCurrent ? 0 : 1
    Behavior on back { enabled: !card.reducedMotion; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

    property real sway: 0
    SequentialAnimation {
        running: card.isCurrent && !card.reducedMotion && !launcher.running && card.show === 0
        loops: Animation.Infinite
        NumberAnimation { target: card; property: "sway"; to: -2.2; duration: 3600; easing.type: Easing.InOutSine }
        NumberAnimation { target: card; property: "sway"; to: 2.2; duration: 7200; easing.type: Easing.InOutSine }
        NumberAnimation { target: card; property: "sway"; to: 0; duration: 3600; easing.type: Easing.InOutSine }
        onStopped: card.sway = 0
    }

    // How far away the eye is. Qt's own 3D rotation fixes this at a distance
    // that makes a box this size look like a toy, so the projection is built here.
    readonly property real eye: 2800 * unit
    readonly property real facing: (turn + sway) * (1 - show) + 7 * show
    readonly property real radians: (facing + (90 - facing) * Math.min(1, flip * 2)) * Math.PI / 180
    readonly property real spineShown: depth * Math.sin(radians)
    readonly property real frontShown: boxWidth * Math.cos(radians) / (1 + boxWidth * Math.sin(radians) / eye)

    // Turns a flat face about the vertical line at originX, keeping the bottom
    // edge at originY level so the box stays standing on the shelf.
    function turned(angle, originX, originY) {
        const cosine = Math.cos(angle), sine = Math.sin(angle)
        const toOrigin = Qt.matrix4x4(1, 0, 0, -originX, 0, 1, 0, -originY, 0, 0, 1, 0, 0, 0, 0, 1)
        const project = Qt.matrix4x4(cosine, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, sine / eye, 0, 0, 1)
        const back = Qt.matrix4x4(1, 0, 0, originX, 0, 1, 0, originY, 0, 0, 1, 0, 0, 0, 0, 1)
        return back.times(project).times(toOrigin)
    }

    Leaving {
        width: card.width
        height: card.height
        unit: card.unit
        gone: card.gone
        from: card.lastSpot - (card.frontShown + card.spineShown) * 0.46 / card.unit

        Item {
            id: lift
            width: card.width
            height: card.height
            scale: card.isCurrent ? 1.0 : 0.92
            opacity: card.receded ? card.recededTo : 1.0
            transformOrigin: Item.Bottom
            visible: card.flip < 0.5
            transform: [
                Scale {
                    origin.x: lift.width / 2
                    origin.y: lift.height
                    xScale: 1 - (1 - card.shownScale) * card.show
                    yScale: xScale
                },
                Translate { x: -card.shift * card.show; y: -(card.hop * 26 + Math.min(1, card.flip * 2) * 14 + card.back * 13) * card.unit }
            ]

            Behavior on scale { enabled: !card.reducedMotion; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
            Behavior on opacity { enabled: !card.reducedMotion; NumberAnimation { duration: 280 } }

            // The shadow it throws, away from the lamp: over the shelf and up the back. Soft, as
            // the lamp's shade is wide, and fainter by day.
            SoftShadow {
                readonly property real cast: card.light ? card.light.lamp * (0.4 + 0.6 * card.light.night) : 0
                visible: cast > 0.01 && card.flip === 0
                opacity: 0.72 * cast * (1 - card.show)
                foot: 16 * card.unit
                head: 62 * card.unit
                x: box.cornerX + card.frontShown * 0.4 - room
                y: lift.height - card.boxHeight * 0.88 - room - 10 * card.unit
                width: card.frontShown * 0.6 + 44 * card.unit + room * 2
                height: card.boxHeight * 0.88 + room * 2
            }

            // Where it touches the shelf: darkest right under it, and gone a finger's width out.
            SoftShadow {
                readonly property real inset: 5 * card.unit
                opacity: 0.8
                foot: 9 * card.unit
                head: 9 * card.unit
                room: 14 * card.unit
                x: (card.width - card.frontShown - card.spineShown) / 2 + inset - room
                y: lift.height - 9 * card.unit - room
                width: card.frontShown + card.spineShown - inset * 2 + room * 2 + 8 * card.unit
                height: 12 * card.unit + room * 2
            }

            // A favourite has a tab standing up behind it, like a marked page.
            // It stops at the box's top edge, which slopes away, so a dimmed box
            // doesn't show it through its cover.
            Rectangle {
                visible: opacity > 0 && card.flip === 0
                opacity: card.favourite ? 1 : 0
                readonly property real far: card.boxWidth * 0.76
                readonly property real edge: box.topY + card.boxHeight * (1 - 1 / (1 + far * Math.sin(card.radians) / card.eye))
                x: box.cornerX + card.frontShown * 0.76
                y: edge - (card.favourite ? 21 : 0) * card.unit
                width: 26 * card.unit
                height: edge - y + 2 * card.unit
                topLeftRadius: 3 * card.unit
                topRightRadius: 3 * card.unit
                color: theme.accent
                Behavior on y { enabled: !card.reducedMotion; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                Behavior on opacity { enabled: !card.reducedMotion; NumberAnimation { duration: 160 } }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2 * card.unit
                    visible: parent.height > 16 * card.unit
                    text: "★"
                    color: theme.accentForeground
                    font.pixelSize: Math.round(13 * card.unit)
                }
            }

            // The discs, coming out past the far edge of the case and turned with it.
            // Drawn together and cut at that edge, so dimming a game on the shelf can't
            // show them through its cover, or through each other. Tucked in on the shelf;
            // they slide out when you land on the game, the last disc going furthest.
            Item {
                id: sleeve
                visible: card.discs > 1
                x: box.cornerX + card.boxWidth - overlap
                y: box.topY
                width: diameter * 0.5
                height: card.boxHeight
                layer.enabled: visible
                layer.smooth: true
                layer.effect: ShaderEffect {
                    property vector4d near: card.light ? card.light.on(card.place + 60).times(box.share * 0.9) : Qt.vector4d(1, 1, 1, 1)
                    property vector4d far: card.light ? card.light.on(card.place + 230).times(box.share * 0.9) : Qt.vector4d(1, 1, 1, 1)
                    fragmentShader: "qrc:/shaders/lit.frag.qsb"
                }
                transform: Matrix4x4 { matrix: card.turned(card.radians, -card.boxWidth + sleeve.overlap, card.boxHeight) }

                readonly property real overlap: Math.max(1, card.unit)
                // Real proportions: an 8 cm disc in a GameCube case, 12 cm in most others.
                readonly property real diameter: Math.min(height * 0.9, card.boxWidth * (card.look.discSize || 0.88))
                readonly property int shown: Math.min(card.discs, 6)

                Repeater {
                    model: sleeve.visible ? sleeve.shown : 0
                    delegate: Item {
                        id: held
                        required property int index
                        readonly property real place: (index + 1) / sleeve.shown
                        width: sleeve.diameter
                        height: width
                        y: (sleeve.height - height) / 2
                        z: sleeve.shown - index
                        x: -width + sleeve.overlap + width * (card.show > 0 || card.flip > 0 ? 0 : card.isCurrent ? 0.44 : 0.1) * place
                        Behavior on x {
                            enabled: !card.reducedMotion
                            NumberAnimation { duration: 460; easing.type: Easing.OutCubic }
                        }

                        Disc {
                            anchors.fill: parent
                            kind: card.look.disc
                            hue: card.hue
                            // Light slides across the grooves as the case sways.
                            // A UMD's shell is square-cornered, so it stays upright.
                            rotation: card.look.disc === "umd" ? card.sway * 0.6 : held.index * 41 + card.sway * 9
                        }
                    }
                }
            }

            // The box. Its corner, where spine meets front, is what's nearest you.
            Item {
                id: box
                // Always the full cell, whatever the box's size. Art arrives after
                // the card is made and changes the box's shape; a layer that resized
                // with it would keep drawing at the old size and lift the box off
                // the shelf.
                anchors.fill: parent
                readonly property real cornerX: (card.width - card.frontShown + card.spineShown) / 2
                readonly property real topY: card.height - card.boxHeight

                // The room's light on it, less on the ones you aren't on.
                property real share: card.isCurrent ? 1 : 0.8
                Behavior on share { enabled: !card.reducedMotion; NumberAnimation { duration: 300 } }
                layer.enabled: true
                layer.samples: 2
                layer.effect: ShaderEffect {
                    readonly property real half: card.width / 2 / card.unit
                    property vector4d near: card.light ? card.light.on(card.place - half).times(box.share) : Qt.vector4d(1, 1, 1, 1)
                    property vector4d far: card.light ? card.light.on(card.place + half).times(box.share) : Qt.vector4d(1, 1, 1, 1)
                    fragmentShader: "qrc:/shaders/lit.frag.qsb"
                }

                Item {
                    id: spine
                    x: box.cornerX - card.depth
                    y: box.topY
                    width: card.depth
                    height: card.boxHeight
                    // Flat first, then turned, so what's on it stays crisp.
                    layer.enabled: true
                    layer.smooth: true
                    layer.mipmap: true
                    layer.effect: card.sealed ? sideFilm : null
                    transform: Matrix4x4 { matrix: card.turned(card.radians - Math.PI / 2, card.depth, card.boxHeight) }

                    BoxSpine {
                        anchors.fill: parent
                        title: card.title
                        system: card.system
                        art: card.hasArt ? card.art : ""
                        aspect: card.aspect
                        plain: drawn.edge
                        unit: card.unit
                    }
                }

                Item {
                    id: front
                    x: box.cornerX
                    y: box.topY
                    width: card.boxWidth
                    height: card.boxHeight
                    layer.enabled: true
                    layer.smooth: true
                    layer.mipmap: true
                    layer.effect: card.sealed ? frontFilm : null
                    transform: Matrix4x4 { matrix: card.turned(card.radians, 0, card.boxHeight) }

                    Image {
                        id: artImage
                        anchors.fill: parent
                        source: card.art === "" ? "" : "file://" + card.art
                        asynchronous: true
                        fillMode: Image.Stretch
                        sourceSize.height: 760
                        mipmap: true
                        smooth: true
                        visible: card.hasArt
                    }

                    GameCover {
                        id: drawn
                        anchors.fill: parent
                        visible: !card.hasArt
                        title: card.title
                        system: card.system
                        hue: card.hue
                        unit: card.unit
                    }

                    // Light falling across the front: brighter at the near corner,
                    // dimmer as the box turns away.
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                            GradientStop { position: 0.45; color: Qt.rgba(0, 0, 0, 0) }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.16) }
                        }
                    }

                    // A soft band of reflected light across the case.
                    Item {
                        anchors.fill: parent
                        clip: true
                        Rectangle {
                            width: parent.width * 0.5
                            height: parent.height * 1.5
                            x: parent.width * 0.12
                            y: -parent.height * 0.25
                            rotation: 16
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, card.gloss) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                            }
                        }
                    }

                    // The corner catches the light, and the top edge a little less.
                    Rectangle {
                        width: Math.max(1, 1.5 * card.unit)
                        height: parent.height
                        color: Qt.rgba(1, 1, 1, 0.42)
                    }
                    Rectangle {
                        width: parent.width
                        height: Math.max(1, card.unit)
                        color: Qt.rgba(1, 1, 1, 0.24)
                    }
                }
            }

            // The film once it's being pulled. Over the box and not in it, as it goes well
            // past the box's edges.
            WrapFilm {
                id: pulled
                anchors.fill: parent
                visible: on
                box: Qt.size(card.boxWidth, card.boxHeight)
                depth: card.depth
                cornerX: box.cornerX
                floorY: card.height
                angle: card.radians
                eye: card.eye
                cardboard: card.cardboard
                seed: card.filmSeed
                lit: card.light ? card.light.on(card.place) : Qt.vector4d(1, 1, 1, 1)
                FrameAnimation { running: pulled.on; onTriggered: pulled.advance(frameTime) }
            }
        }
    }

    // Still wrapped, and yours to unwrap.
    property bool unwrapped: false
    readonly property bool wrapped: isCurrent && sealed && !unwrapped && !reducedMotion
    // The last hand on it was the mouse's.
    property bool byMouse: false

    MouseArea {
        id: reachFor
        // Held up to be unwrapped, you can take hold anywhere: the box is bigger than
        // it stood on the shelf, and the film hangs well off it.
        readonly property bool unwrapping: card.wrapped && card.show > 0
        readonly property real reach: unwrapping ? 3000 * card.unit : 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: -reach
        width: card.frontShown + card.spineShown + reach * 2
        height: card.boxHeight + reach * 2
        cursorShape: !unwrapping ? Qt.PointingHandCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // A drag pulls the film, where on an open box it would move the shelf.
        preventStealing: card.wrapped

        // Measured in the window, as the box moves under the hand.
        property point from
        property point at
        property bool dragged: false

        function tug() {
            if (pressed && dragged && pulled.on)
                pulled.drag((at.x - from.x) / card.shownScale, (at.y - from.y) / card.shownScale)
        }
        function letGo() {
            if (dragged && pulled.on)
                pulled.pull(0, 0)
        }

        onPressed: mouse => {
            from = at = mapToItem(null, mouse.x, mouse.y)
            dragged = false
            card.byMouse = true
            nudge.stop()
        }
        onPositionChanged: mouse => {
            if (!(mouse.buttons & Qt.LeftButton) || !(card.wrapped || pulled.on))
                return
            at = mapToItem(null, mouse.x, mouse.y)
            if (!dragged && Math.hypot(at.x - from.x, at.y - from.y) > 8 * card.unit) {
                dragged = true
                // Straight off the shelf: it comes up to meet your hand.
                if (card.show === 0)
                    card.activated()
            }
            tug()
        }
        onClicked: mouse => {
            if (dragged)
                return
            if (!card.isCurrent)
                card.picked()
            else if (mouse.button === Qt.RightButton)
                card.turnedOver()
            else if (!unwrapping)
                card.activated()
            else if (pulled.on)
                nudge.restart()
        }
        // Held rather than clicked: the same, with your finger still down.
        onPressAndHold: mouse => {
            if (card.isCurrent && !dragged && !unwrapping && !pulled.on && mouse.button === Qt.LeftButton)
                card.heldDown()
        }
        onReleased: { letGo(); gamepad.confirmReleased() }
        onCanceled: letGo()

        Connections {
            target: pulled
            // Once it's ready to be pulled, if you already are.
            function onOnChanged() { Qt.callLater(reachFor.tug) }
        }
        // A click doesn't open it. The corner lifts, to show where it gives.
        SequentialAnimation {
            id: nudge
            ScriptAction { script: pulled.pull(-0.5, -0.2) }
            PauseAnimation { duration: 170 }
            ScriptAction { script: pulled.pull(0, 0) }
        }
    }
}
