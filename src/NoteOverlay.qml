import QtQuick
import "room/things.js" as Things

// A sheet of paper tacked up over the shelf, for help, errors and the goodbye question.
Item {
    id: note
    property real unit: 1
    property bool reducedMotion: false
    property bool shown: false
    property RoomLight light
    // How large a sheet.
    property real size: 1
    default property alias content: holder.data
    // The room there is to write in.
    readonly property real wide: holder.width

    visible: opacity > 0
    opacity: shown && paper.ready ? 1 : 0
    Behavior on opacity { enabled: !note.reducedMotion; NumberAnimation { duration: 160 } }

    // Swallows clicks so the shelf behind can't be touched.
    MouseArea { anchors.fill: parent; hoverEnabled: true }
    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.22 }

    Item {
        id: sheet
        readonly property var box: Things.boxes.note
        readonly property real k: note.unit * note.size
        width: box[2] * k
        height: box[3] * k
        x: (box[0] + box[2] / 2) * note.unit - width / 2
        y: (box[1] + box[3] / 2 - (1 - note.size) * 60) * note.unit - height / 2
        // Hung from its pin.
        transformOrigin: Item.Top
        rotation: note.shown || note.reducedMotion ? 0 : -2.4
        Behavior on rotation { enabled: !note.reducedMotion; NumberAnimation { duration: 420; easing.type: Easing.OutBack } }

        SoftShadow {
            opacity: 0.6
            foot: 20 * sheet.k
            head: 12 * sheet.k
            room: 34 * sheet.k
            x: 2 * sheet.k - room
            y: 10 * sheet.k - room
            width: parent.width + room * 2
            height: parent.height + room * 2
        }
        // Fetched when it's wanted.
        Thing { id: paper; name: note.shown || note.visible ? "note" : ""; unit: sheet.k; light: note.light; shadow: 0 }

        Item {
            id: holder
            x: 42 * note.unit * Math.sqrt(note.size)
            y: 62 * sheet.k
            width: parent.width - x * 2
            height: parent.height - y - 24 * note.unit
            rotation: -0.3
        }
    }
}
