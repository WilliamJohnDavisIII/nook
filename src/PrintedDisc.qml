import QtQuick
import QtQuick.Effects

// A disc you can turn over: the printed side, cut from the game's cover, and the
// shiny side underneath.
Item {
    id: printed
    property string kind: "silver"
    property string art: ""
    property int hue: 200
    // Degrees turned over: 0 is the printed side, 180 the shiny one.
    property real over: 0
    // Where the light sits on the shiny side.
    property real light: 0

    readonly property real facing: Math.cos(over * Math.PI / 180)
    readonly property bool umd: kind === "umd"

    Item {
        anchors.fill: parent
        transform: Scale { origin.x: printed.width / 2; xScale: Math.max(0.03, Math.abs(printed.facing)) }

        Disc {
            anchors.fill: parent
            visible: printed.umd || printed.facing < 0 || printed.art === ""
            kind: printed.kind
            hue: printed.hue
            rotation: printed.umd ? 0 : printed.light
        }

        Item {
            id: face
            // Inside a UMD's shell, only its window shows the print.
            anchors.centerIn: parent
            width: parent.width * (printed.umd ? 0.78 : 1)
            height: width
            visible: printed.facing >= 0 && printed.art !== ""

            Image {
                id: artwork
                anchors.fill: parent
                source: printed.art === "" ? "" : "file://" + printed.art
                sourceSize.height: 760
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
                layer.enabled: true
            }
            Item {
                id: round
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                Rectangle {
                    anchors.centerIn: parent
                    readonly property real ring: parent.width * 0.42
                    width: parent.width
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: ring
                    border.color: "white"
                    antialiasing: true
                }
            }
            MultiEffect {
                anchors.fill: parent
                source: artwork
                maskEnabled: true
                maskSource: round
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.color: Qt.rgba(1, 1, 1, 0.45)
                border.width: Math.max(1, width * 0.006)
            }
            // The clear hub.
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.24
                height: width
                radius: width / 2
                color: "transparent"
                border.color: printed.kind === "black" ? "#26262e" : "#d4d7dd"
                border.width: width * 0.24
            }
        }
    }
}
