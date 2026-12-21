import QtQuick
import QtQuick.Particles

// New Year's: a few fireworks a long way off, quiet and seldom, behind everything.
Item {
    id: sky
    property real unit: 1
    property bool paused: false

    ParticleSystem { id: sparks; running: sky.visible; paused: sky.paused }

    Repeater {
        model: ["#f0b66a", "#e58a8a", "#9ec4e6"]
        delegate: Item {
            id: shell
            required property string modelData
            required property int index
            ImageParticle {
                system: sparks
                groups: ["burst" + shell.index]
                source: "qrc:///particleresources/glowdot.png"
                color: shell.modelData
                colorVariation: 0.15
                alpha: theme.dark ? 0.9 : 1
                entryEffect: ImageParticle.Fade
            }
            Emitter {
                id: burst
                system: sparks
                group: "burst" + shell.index
                enabled: false
                lifeSpan: 1900
                lifeSpanVariation: 500
                size: 19 * sky.unit
                endSize: 5 * sky.unit
                velocity: AngleDirection { angleVariation: 360; magnitude: 95 * sky.unit; magnitudeVariation: 38 * sky.unit }
                acceleration: PointDirection { y: 34 * sky.unit }
            }
            Timer {
                running: sky.visible && !sky.paused
                interval: 900 + shell.index * 1300
                repeat: true
                onTriggered: {
                    burst.burst(70, sky.width * (0.12 + Math.random() * 0.7), sky.height * (0.1 + Math.random() * 0.26))
                    interval = 3200 + Math.random() * 5200
                }
            }
        }
    }
}
