import QtQuick
import "room/things.js" as Things

// What's kept on a shelf besides games: before the first one, or after the last. The same
// shelf always has the same things on it, but for the cat, who goes where it likes.
Item {
    id: trinkets
    property string shelfId: ""
    // Which end of the shelf: "left" of the games or "right" of them.
    property string end: "right"
    property bool cat: false
    property real unit: 1
    property bool still: false
    property bool asleep: false
    property RoomLight light
    // Across the room, where this item's left edge is.
    property real from: 1048
    // How far the shelf has moved on from these, in games.
    property real gone: 0
    // Whether anything's playing on the radio.
    property bool playing: false
    readonly property real listTop: 200

    readonly property var right_: cat ? [["plant"], ["blanket"], ["cat"]] : shelfId === "" ? [] : Things.after(shelfId)
    readonly property var left_: shelfId === "" ? [] : Things.before(shelfId)
    property var things: end === "right" ? right_ : left_

    Repeater {
        model: trinkets.things
        delegate: Leaving {
            id: spot
            required property var modelData
            readonly property string name: modelData[0]
            readonly property var box: Things.boxes[name] || [0, 0, 1, 1]
            readonly property real middle: modelData.length > 1 ? modelData[1] : box[0] + box[2] / 2 - 1048
            x: (middle - box[2] / 2) * trinkets.unit
            y: (box[1] - trinkets.listTop) * trinkets.unit
            width: box[2] * trinkets.unit
            height: box[3] * trinkets.unit
            unit: trinkets.unit
            gone: trinkets.gone
            from: trinkets.from + middle - box[2] / 2 + gone * step

            Loader {
                sourceComponent: spot.name === "cat" ? cat_ : spot.name === "radio" ? radio_ : plain_
            }
            Component {
                id: plain_
                Thing {
                    name: spot.name
                    unit: trinkets.unit
                    light: trinkets.light
                    place: trinkets.from + spot.middle
                    tint: spot.name === "blanket" ? theme.finish.wool : Qt.vector4d(1, 1, 1, 1)
                }
            }
            Component {
                id: radio_
                Thing {
                    name: "radio"
                    unit: trinkets.unit
                    light: trinkets.light
                    place: trinkets.from + spot.middle
                    // The dial's little bulb.
                    Image {
                        source: "qrc:/glow.svg"
                        width: Things.dial[2] * 3.4 * trinkets.unit
                        height: width
                        x: Things.dial[0] * trinkets.unit - width / 2
                        y: Things.dial[1] * trinkets.unit - height / 2
                        opacity: trinkets.playing ? 0.35 + 0.4 * trinkets.light.night : 0
                        Behavior on opacity { enabled: !trinkets.still; NumberAnimation { duration: 700 } }
                    }
                }
            }
            Component {
                id: cat_
                Cat {
                    unit: trinkets.unit
                    light: trinkets.light
                    place: trinkets.from + spot.middle
                    still: trinkets.still || trinkets.asleep
                }
            }
        }
    }
}
