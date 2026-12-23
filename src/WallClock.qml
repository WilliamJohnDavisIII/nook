import QtQuick

// The hands on the drawer's clock. Its face is in the room's picture.
Item {
    id: clock
    property real unit: 1
    property RoomLight light
    property date now: new Date()
    width: 76 * unit
    height: width
    Timer { interval: 5000; running: true; repeat: true; onTriggered: clock.now = new Date() }

    component Hand: Rectangle {
        property real turn: 0
        property real length: 20
        width: 3 * clock.unit
        height: (length + 4) * clock.unit
        x: (clock.width - width) / 2
        y: clock.height / 2 - length * clock.unit
        radius: width / 2
        color: "#241d17"
        antialiasing: true
        transform: Rotation { origin.x: clock.unit * 1.5; origin.y: length * clock.unit; angle: turn }
    }
    Hand { length: 17; width: 3.2 * clock.unit; turn: (clock.now.getHours() % 12 + clock.now.getMinutes() / 60) * 30 }
    Hand { length: 27; width: 2 * clock.unit; turn: clock.now.getMinutes() * 6 }
    Rectangle { anchors.centerIn: parent; width: 5 * clock.unit; height: width; radius: width / 2; color: "#241d17" }
}
