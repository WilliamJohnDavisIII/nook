import QtQuick
import QtQuick.Effects

// The empty drawer: the consoles themselves, standing on their shelves. On All,
// every system Nook plays stands in its family's row, so the empty drawer is also
// the list of what it can play. On a family, that family's consoles. Either way
// they're links to their shelves, so reaching for one lifts it off the line as its
// shadow softens. Alone on its own shelf, a console is only a picture: it's
// already where it would lead, so it doesn't respond at all.
Item {
    id: lineup
    property real unit: 1
    property bool reducedMotion: false
    // The shelf being shown: empty for All, "family:x", or one system's id.
    property string only: ""
    signal chosen(string id)

    readonly property bool isAll: only === ""
    readonly property bool isFamily: only.startsWith("family:")
    readonly property bool linked: isAll || isFamily

    // Each picture's width on screen, and its drawing's own proportions. The
    // drawings end exactly at the console's base, so it meets the line.
    readonly property var drawings: ({
        nes: { wide: 300, ratio: 200 / 480 },
        snes: { wide: 300, ratio: 262 / 480 },
        n64: { wide: 290, ratio: 230 / 480 },
        gc: { wide: 215, ratio: 312 / 360 },
        wii: { wide: 74, ratio: 420 / 140 },
        gb: { wide: 104, ratio: 330 / 200 },
        gbc: { wide: 100, ratio: 320 / 200 },
        gba: { wide: 210, ratio: 200 / 420 },
        nds: { wide: 160, ratio: 340 / 300 },
        ps1: { wide: 300, ratio: 262 / 480 },
        ps2: { wide: 150, ratio: 396 / 260 },
        psp: { wide: 250, ratio: 200 / 480 }
    })

    readonly property var families: [
        { id: "nintendo", label: "Nintendo" },
        { id: "handheld", label: "Game Boy & DS" },
        { id: "playstation", label: "PlayStation" }
    ]
    readonly property var groups: isAll ? families
                                  : isFamily ? families.filter(f => "family:" + f.id === only)
                                  : [{ id: "", label: "" }]
    readonly property real zoom: isAll ? 0.56 : isFamily ? 0.86 : 1.45
    readonly property real standHeight: 250 * unit * zoom

    implicitHeight: column.implicitHeight
    implicitWidth: column.implicitWidth

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 26 * lineup.unit

        Repeater {
            model: lineup.groups
            delegate: Item {
                id: group
                required property var modelData
                readonly property var consoles: lineup.isAll || lineup.isFamily
                                                ? library.lineup(modelData.id)
                                                : library.lineup("").filter(c => c.id === lineup.only)

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(row.implicitWidth, line.width)
                height: lineup.standHeight + (lineup.isAll ? 44 : 54) * lineup.unit

                // The family's name, quietly, at the end of its shelf.
                Text {
                    visible: lineup.isAll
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
                            readonly property var drawing: lineup.drawings[modelData.id] || { wide: 200, ratio: 0.6 }
                            width: drawing.wide * lineup.unit * lineup.zoom
                            height: group.height

                            readonly property real pictureHeight: width * drawing.ratio
                            readonly property bool hovered: lineup.linked && mouse.containsMouse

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
                                width: parent.width * (0.96 - stand.reach * 0.14)
                                height: 14 * lineup.unit * Math.min(1, lineup.zoom + 0.3)
                                radius: height / 2
                                color: "black"
                                // Lighter and tighter the further the console is off the shelf.
                                opacity: (theme.dark ? 0.55 : 0.24) * (1 - stand.reach * 0.45)
                                layer.enabled: true
                                layer.effect: MultiEffect { blurEnabled: true; blur: 0.7; blurMax: 20 }
                            }

                            Image {
                                source: "qrc:/consoles/" + stand.modelData.id + ".svg"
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
                                visible: !lineup.isAll || stand.hovered
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: lineup.standHeight + (lineup.isAll ? 12 : 20) * lineup.unit
                                text: stand.modelData.label
                                color: theme.foreground
                                opacity: 0.68 + stand.reach * 0.32
                                font.pixelSize: Math.round((lineup.isAll ? 14 : 17) * lineup.unit)
                            }

                            // Only the console and its name, and it stays still while the
                            // picture lifts, so the hover can't flicker at the edge.
                            MouseArea {
                                id: mouse
                                visible: lineup.linked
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
