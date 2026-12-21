import QtQuick
import QtQuick.Effects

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
    property real peel: 0
    property real shift: 300 * unit
    property real shownScale: 0.7
    // Being turned over: at 0.5 it's edge on, and from there its card takes over.
    property real flip: 0
    z: show > 0 || flip > 0 ? 1 : 0

    property real unit: 1
    property bool reducedMotion: false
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
    readonly property real fitHeight: Math.min(height * 0.97, width * 0.82 / aspect)
    readonly property real boxWidth: fitHeight * aspect
    readonly property real boxHeight: fitHeight
    readonly property real depth: boxWidth * thickness

    // Turned away by this many degrees, enough to read its side; the selected one
    // faces you more.
    property real turn: isCurrent ? 25 : 32
    Behavior on turn { enabled: !card.reducedMotion; NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }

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

    Item {
        id: lift
        width: parent.width
        height: parent.height
        scale: card.isCurrent ? 1.0 : 0.76
        opacity: card.receded ? card.recededTo : card.isCurrent ? 1.0 : 0.74
        transformOrigin: Item.Bottom
        visible: card.flip < 0.5
        transform: [
            Scale {
                origin.x: lift.width / 2
                origin.y: lift.height
                xScale: 1 - (1 - card.shownScale) * card.show
                yScale: xScale
            },
            Translate { x: -card.shift * card.show; y: -(card.hop * 26 + Math.min(1, card.flip * 2) * 14) * card.unit }
        ]

        Behavior on scale { enabled: !card.reducedMotion; NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
        Behavior on opacity { enabled: !card.reducedMotion; NumberAnimation { duration: 280 } }

        // Where it touches the shelf: darkest right under the box, fading to
        // nothing, so it never reads as a ledge.
        Rectangle {
            readonly property real inset: 6 * card.unit
            x: (card.width - card.frontShown - card.spineShown) / 2 + inset
            y: lift.height - height / 2
            width: card.frontShown + card.spineShown - inset * 2
            height: (card.isCurrent ? 26 : 14) * card.unit
            radius: height / 2
            opacity: theme.dark ? 0.7 : 0.4
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0) }
                GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.8) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0) }
            }
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 0.7; blurMax: 20; autoPaddingEnabled: true }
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

            property real shadowStrength: card.isCurrent ? 1 : 0
            Behavior on shadowStrength { enabled: !card.reducedMotion; NumberAnimation { duration: 300 } }

            layer.enabled: true
            layer.samples: 2
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                shadowEnabled: box.shadowStrength > 0.01
                shadowBlur: 1.0
                shadowOpacity: (theme.dark ? 0.55 : 0.26) * box.shadowStrength
                shadowHorizontalOffset: 12 * card.unit
                shadowVerticalOffset: 6 * card.unit
                shadowColor: "black"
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
                transform: Matrix4x4 { matrix: card.turned(card.radians - Math.PI / 2, card.depth, card.boxHeight) }

                BoxSpine {
                    anchors.fill: parent
                    title: card.title
                    system: card.system
                    art: card.hasArt ? card.art : ""
                    aspect: card.aspect
                    plain: drawn.edge
                    sealed: card.sealed && card.peel < 0.5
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

                // Never opened: still in its wrap. Tighter light than the box's own,
                // a seam across, and now and then a glint going over. It comes off
                // from the right, bunching up as it goes.
                Item {
                    id: wrap
                    visible: card.sealed && card.peel < 1
                    width: parent.width * (1 - card.peel)
                    height: parent.height
                    clip: true

                    Rectangle {
                        width: front.width
                        height: parent.height
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.2) }
                            GradientStop { position: 0.1; color: Qt.rgba(1, 1, 1, 0.05) }
                            GradientStop { position: 0.86; color: Qt.rgba(1, 1, 1, 0.03) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.16) }
                        }
                    }
                    // Creases pulled tight at the corners.
                    Repeater {
                        model: [[0.02, 0.05, 38, 0.2], [0.05, 0.02, 52, 0.15], [0.86, 0.93, 40, 0.18], [0.8, 0.96, 28, 0.13], [0.88, 0.06, -42, 0.16], [0.01, 0.92, -36, 0.16]]
                        delegate: Rectangle {
                            required property var modelData
                            x: front.width * modelData[0]
                            y: front.height * modelData[1]
                            width: front.width * modelData[3]
                            height: Math.max(1, 1.6 * card.unit)
                            rotation: modelData[2]
                            color: Qt.rgba(1, 1, 1, 0.34)
                            antialiasing: true
                        }
                    }
                    Rectangle {
                        y: front.height * 0.72
                        width: front.width
                        height: Math.max(1, card.unit)
                        color: Qt.rgba(1, 1, 1, 0.2)
                    }
                    Rectangle {
                        id: glint
                        property real pass: 0.16
                        x: front.width * (pass * 1.7 - 0.45)
                        y: -front.height * 0.25
                        width: front.width * 0.13
                        height: front.height * 1.5
                        rotation: 24
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.34) }
                            GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.12) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                        }
                        SequentialAnimation on pass {
                            running: wrap.visible && card.isCurrent && !card.reducedMotion && !launcher.running
                            loops: Animation.Infinite
                            PauseAnimation { duration: 2600 }
                            NumberAnimation { to: 1; duration: 1300; easing.type: Easing.InOutSine }
                            PropertyAction { value: 0 }
                            PauseAnimation { duration: 1400 }
                            NumberAnimation { to: 0.16; duration: 500; easing.type: Easing.OutSine }
                        }
                    }
                    Rectangle {
                        visible: card.peel > 0
                        anchors.right: parent.right
                        width: front.width * (0.05 + card.peel * 0.1)
                        height: parent.height
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.3) }
                            GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0.65) }
                            GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.25) }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.75) }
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
    }

    MouseArea {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: card.frontShown + card.spineShown
        height: card.boxHeight
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (!card.isCurrent)
                card.picked()
            else if (mouse.button === Qt.RightButton)
                card.turnedOver()
            else
                card.activated()
        }
        // Held rather than clicked: the same, with your finger still down.
        onPressAndHold: mouse => { if (card.isCurrent && mouse.button === Qt.LeftButton) card.heldDown() }
        onReleased: gamepad.confirmReleased()
    }
}
