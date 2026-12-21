import QtQuick

// The whole bookcase at a glance, down the left edge: every console in shelf
// order, a gap between families, and the one you're on standing out. Pointing at
// one says its name. It's what tells you where up and down will take you.
Item {
    id: rail
    property real unit: 1
    property bool reducedMotion: false
    signal chosen(string id)

    readonly property var shelves: library.shelves
    readonly property int at: shelves.findIndex(s => s.id === library.shelf)
    readonly property real slotWidth: 64 * unit
    readonly property real slotHeight: 44 * unit

    width: slotWidth
    height: column.height

    Column {
        id: column

        Repeater {
            id: entries
            model: rail.shelves

            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool here: index === rail.at
                readonly property bool newFamily: index > 0 && rail.shelves[index - 1].family !== modelData.family

                width: rail.width
                height: rail.slotHeight + (newFamily ? 18 * rail.unit : 0)

                Item {
                    id: slot
                    anchors.bottom: parent.bottom
                    width: rail.slotWidth
                    height: rail.slotHeight
                    opacity: entry.here ? 1 : hover.containsMouse ? 0.85 : 0.5
                    scale: entry.here ? 1.25 : 1
                    Behavior on opacity { enabled: !rail.reducedMotion; NumberAnimation { duration: 180 } }
                    Behavior on scale { enabled: !rail.reducedMotion; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                    Image {
                        visible: !["recent", "favourites"].includes(entry.modelData.id)
                        anchors.centerIn: parent
                        width: 50 * rail.unit
                        height: 30 * rail.unit
                        source: visible ? "qrc:/consoles/" + entry.modelData.id + ".svg" : ""
                        sourceSize.height: Math.ceil(30 * rail.unit * 2.6)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                    Text {
                        visible: entry.modelData.id === "favourites"
                        anchors.centerIn: parent
                        text: "★"
                        color: theme.foreground
                        font.pixelSize: Math.round(22 * rail.unit)
                    }
                    // Recently played has no console: a small ring, like a clock face.
                    Rectangle {
                        visible: entry.modelData.id === "recent"
                        anchors.centerIn: parent
                        width: 18 * rail.unit
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.color: theme.foreground
                        border.width: Math.max(1.5, 2 * rail.unit)
                    }
                }

                // Its name, over whatever is beside it, so it needs a ground of its own.
                Rectangle {
                    x: rail.slotWidth + 12 * rail.unit
                    anchors.verticalCenter: slot.verticalCenter
                    width: name.width + 24 * rail.unit
                    height: name.height + 12 * rail.unit
                    radius: Math.min(6 * rail.unit, theme.radius)
                    color: theme.background
                    border.color: theme.muted
                    border.width: Math.max(1, rail.unit)
                    visible: opacity > 0
                    opacity: hover.containsMouse ? 0.96 : 0
                    Behavior on opacity { enabled: !rail.reducedMotion; NumberAnimation { duration: 140 } }
                    Text {
                        id: name
                        anchors.centerIn: parent
                        text: entry.modelData.label
                        color: theme.foreground
                        font.pixelSize: Math.round(16 * rail.unit)
                    }
                }

                MouseArea {
                    id: hover
                    // Out to the edge of the screen, so it's easy to hit.
                    x: -rail.x
                    anchors.bottom: parent.bottom
                    width: rail.slotWidth + rail.x + 8 * rail.unit
                    height: rail.slotHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rail.chosen(entry.modelData.id)
                }
            }
        }
    }

    // Slides to wherever you are.
    Rectangle {
        readonly property Item entry: entries.count > 0 && rail.at >= 0 ? entries.itemAt(rail.at) : null
        visible: entry !== null
        x: -14 * rail.unit
        width: Math.max(2, 2.5 * rail.unit)
        height: 22 * rail.unit
        radius: width / 2
        color: theme.foreground
        opacity: 0.85
        y: entry ? entry.y + entry.height - rail.slotHeight / 2 - height / 2 : 0
        Behavior on y { enabled: !rail.reducedMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }
}
