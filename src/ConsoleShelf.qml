import QtQuick
import QtQuick.Effects

// The empty drawer: every console Nook plays, standing in its family's row, so
// the empty drawer is also the list of what it can play. Reaching for one lifts
// it off the line as its shadow softens, and choosing it says where its games go.
Item {
    id: lineup
    property real unit: 1
    property bool reducedMotion: false
    signal chosen(string id)

    // Every picture ends exactly at the console's base, so it meets the line. How
    // wide and how tall each stands comes from library.look().
    readonly property var rows: [
        [{ id: "nintendo", label: "Nintendo" }],
        [{ id: "handheld", label: "Game Boy & DS" }],
        [{ id: "sega", label: "Sega" }, { id: "playstation", label: "PlayStation" }]
    ]
    readonly property real zoom: 0.56
    readonly property real standHeight: 250 * unit * zoom

    implicitHeight: column.implicitHeight
    implicitWidth: column.implicitWidth

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 26 * lineup.unit

        Repeater {
            model: lineup.rows
            delegate: Row {
                required property var modelData
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 54 * lineup.unit

                Repeater {
                    model: parent.modelData
                    delegate: Item {
                        id: group
                        required property var modelData
                        readonly property var consoles: library.lineup(modelData.id)

                        width: Math.max(row.implicitWidth, line.width)
                        height: lineup.standHeight + 44 * lineup.unit

                        // The family's name, quietly, at the end of its shelf.
                        Text {
                            anchors.left: line.left
                            y: lineup.standHeight + 12 * lineup.unit
                            text: group.modelData.label
                            color: theme.foreground
                            opacity: 0.42
                            font.pixelSize: Math.round(13 * lineup.unit)
                            font.letterSpacing: 1.2 * lineup.unit
                            font.capitalization: Font.AllUppercase
                        }

                        Row {
                            id: row
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 42 * lineup.unit * Math.min(1, lineup.zoom + 0.2)

                            Repeater {
                                model: group.consoles
                                delegate: Item {
                                    id: stand
                                    required property var modelData
                                    width: library.look(modelData.id).consoleWidth * lineup.unit * lineup.zoom
                                    height: group.height

                                    readonly property real pictureHeight: width * library.look(modelData.id).consoleRatio
                                    readonly property bool hovered: mouse.containsMouse

                                    // Everything about reaching for a console hangs off this one
                                    // number, so the lift, the shadow and the label move as one.
                                    property real reach: hovered ? 1 : 0
                                    Behavior on reach {
                                        enabled: !lineup.reducedMotion
                                        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                    }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: lineup.standHeight - height / 2
                                        width: parent.width * (library.look(stand.modelData.id).footprint - stand.reach * 0.14)
                                        height: 14 * lineup.unit * Math.min(1, lineup.zoom + 0.3)
                                        radius: height / 2
                                        color: "black"
                                        // Lighter and tighter the further the console is off the shelf.
                                        opacity: (theme.dark ? 0.55 : 0.24) * (1 - stand.reach * 0.45)
                                        layer.enabled: true
                                        layer.effect: MultiEffect { blurEnabled: true; blur: 0.7; blurMax: 20 }
                                    }

                                    Image {
                                        // Only when the drawer is empty: they're big pictures to open for nothing.
                                        source: lineup.visible ? library.consoleArt(stand.modelData.id) : ""
                                        width: parent.width
                                        height: stand.pictureHeight
                                        y: lineup.standHeight - height - stand.reach * 14 * lineup.unit * Math.min(1, lineup.zoom + 0.3)
                                        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: true
                                        scale: 1 + stand.reach * 0.03
                                        transformOrigin: Item.Bottom
                                    }

                                    Text {
                                        visible: stand.hovered
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: lineup.standHeight + 12 * lineup.unit
                                        text: stand.modelData.label
                                        color: theme.foreground
                                        opacity: 0.68 + stand.reach * 0.32
                                        font.pixelSize: Math.round(14 * lineup.unit)
                                    }

                                    // Only the console and its name, and it stays still while the
                                    // picture lifts, so the hover can't flicker at the edge.
                                    MouseArea {
                                        id: mouse
                                        y: lineup.standHeight - stand.pictureHeight
                                        width: parent.width
                                        height: parent.height - y
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: lineup.chosen(stand.modelData.id)
                                    }
                                }
                            }
                        }

                        // The same line the games stand on, so an empty drawer is still the drawer.
                        Rectangle {
                            id: line
                            y: lineup.standHeight
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.max(row.width + 90 * lineup.unit * lineup.zoom, 500 * lineup.unit * Math.min(1, lineup.zoom + 0.2))
                            height: Math.max(1, lineup.unit)
                            color: theme.foreground
                            opacity: 0.22
                        }
                    }
                }
            }
        }
    }
}
