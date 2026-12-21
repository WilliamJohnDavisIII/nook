import QtQuick
import QtQuick.Effects

// The room behind the shelf: the current game's art, blurred until it's only a
// mood, with two slow drifts of colour and the theme's own background over it.
Item {
    id: room
    property string art: ""
    property int hue: 220
    property bool hasGame: false
    property bool reducedMotion: false
    property bool paused: false
    property real unit: 1

    // How long one game's colours take to melt in. Everything else follows it.
    readonly property int blendTime: reducedMotion ? 0 : 1500
    property int shownHue: hue
    property string shownKey: ""

    onArtChanged: settle.start()
    onHueChanged: settle.start()
    onHasGameChanged: settle.start()
    Component.onCompleted: spawn()

    // Changing shelves passes through a moment with no game, then the first game,
    // then the right one, all within a few frames. Waiting a beat means only where
    // it actually lands reaches the screen, and while scrolling it still catches
    // every game you pass.
    Timer {
        id: settle
        interval: 80
        onTriggered: room.spawn()
    }

    function spawn() {
        const key = hasGame ? art + "|" + hue : "empty"
        if (key === shownKey)
            return
        shownKey = key
        shownHue = hue
        moodLayer.createObject(stack, { art: art, tint: hue, empty: !hasGame })
    }

    // Once a layer has fully faded in, everything under it is hidden for good.
    function covered(layer) {
        for (const child of stack.children) {
            if (child === layer)
                return
            child.destroy()
        }
    }

    // One game's colours. A layer's picture never changes once it exists: each new
    // game gets a new layer that fades in over all the others, so however fast you
    // scroll, the wall is always blending through them and can never jump.
    Component {
        id: moodLayer
        Item {
            id: layer
            property string art: ""
            property int tint: 220
            property bool empty: false
            readonly property bool loaded: art === "" || picture.status === Image.Ready || picture.status === Image.Error

            anchors.fill: parent
            opacity: 0

            function reveal() {
                if (loaded && !fade.running && opacity === 0)
                    fade.start()
            }
            onLoadedChanged: reveal()
            Component.onCompleted: reveal()

            NumberAnimation {
                id: fade
                target: layer
                property: "opacity"
                to: 1
                duration: room.blendTime
                easing.type: Easing.InOutSine
                onFinished: room.covered(layer)
            }

            Rectangle {
                anchors.fill: parent
                color: layer.empty ? theme.surface : Qt.hsla(layer.tint / 360, 0.3, theme.dark ? 0.2 : 0.8, 1)
            }
            Image {
                id: picture
                anchors.fill: parent
                source: layer.art === "" ? "" : "file://" + layer.art
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(20, 20)
                asynchronous: true
            }
        }
    }

    Rectangle { anchors.fill: parent; color: theme.background }

    Item {
        id: mood
        anchors.fill: parent
        layer.enabled: true
        // Small on purpose: blurring a tiny picture is cheap, and softer for it.
        layer.textureSize: Qt.size(Math.max(1, width / 14), Math.max(1, height / 14))
        layer.smooth: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            // Past recognising anything: only the colours should survive.
            blurMultiplier: 3
        }

        Item {
            id: stack
            objectName: "moodStack"
            anchors.fill: parent
        }

        Repeater {
            model: 2
            delegate: Rectangle {
                id: drift
                required property int index
                readonly property real size: room.width * (index === 0 ? 0.5 : 0.38)
                width: size
                height: size
                radius: size / 2
                color: Qt.hsla(((room.shownHue + (index === 0 ? 30 : -40)) % 360 + 360) % 360 / 360, 0.34, theme.dark ? 0.34 : 0.72, 1)
                opacity: 0.55
                x: room.width * (index === 0 ? 0.62 : -0.06) + wander * room.width * 0.12
                y: room.height * (index === 0 ? -0.2 : 0.46) + wander * room.height * (index === 0 ? 0.12 : -0.1)
                Behavior on color { enabled: !room.reducedMotion; ColorAnimation { duration: room.blendTime; easing.type: Easing.InOutSine } }

                property real wander: 0
                SequentialAnimation on wander {
                    running: !room.reducedMotion && !room.paused
                    loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: drift.index === 0 ? 23000 : 31000; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -1; duration: drift.index === 0 ? 29000 : 37000; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // The hour outside: amber low down at dawn and dusk, a cool dark from above at
    // night, and Halloween's own glow.
    Rectangle {
        anchors.fill: parent
        opacity: season.day === "halloween" ? 1 : season.warmth * 0.55
        visible: opacity > 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.85, 0.42, 0.3, 0.1) }
            GradientStop { position: 1.0; color: Qt.rgba(0.98, 0.6, 0.24, 0.9) }
        }
        Behavior on opacity { enabled: !room.reducedMotion; NumberAnimation { duration: 4000 } }
    }
    Rectangle {
        anchors.fill: parent
        opacity: season.night * (theme.dark ? 0.4 : 0.16)
        visible: opacity > 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.08, 0.12, 0.32, 0.95) }
            GradientStop { position: 1.0; color: Qt.rgba(0.1, 0.1, 0.24, 0.25) }
        }
    }

    // The theme stays in charge: its background washes over the mood, more
    // strongly at the bottom where the words sit.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(theme.background, theme.dark ? 0.66 : 0.68) }
            GradientStop { position: 0.62; color: Qt.alpha(theme.background, theme.dark ? 0.52 : 0.56) }
            GradientStop { position: 1.0; color: Qt.alpha(theme.background, theme.dark ? 0.9 : 0.9) }
        }
    }

    // A little of that light gets past the theme's wash too, from below, or an
    // evening would be too faint to notice.
    Rectangle {
        anchors.fill: parent
        opacity: season.day === "halloween" ? 0.24 : season.warmth * 0.12
        visible: opacity > 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.9, 0.42, 0.12, 0.1) }
            GradientStop { position: 0.55; color: Qt.rgba(0.95, 0.46, 0.12, 0.5) }
            GradientStop { position: 1.0; color: Qt.rgba(1.0, 0.52, 0.14, 1) }
        }
        Behavior on opacity { enabled: !room.reducedMotion; NumberAnimation { duration: 4000 } }
    }
}
