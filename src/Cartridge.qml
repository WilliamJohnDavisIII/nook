import QtQuick

// A cartridge out of its box, front on: each system's own shape, with a label cut
// from the game's cover and a row of contacts along the bottom.
Item {
    id: cart
    property string system: "snes"
    property string art: ""
    property string title: ""
    property int hue: 200
    property real contacts: 1

    readonly property var shapes: ({
        nes: { aspect: 0.9, body: "#8b8a88", label: [0.3, 0.05, 0.62, 0.66], corner: 0.015, top: 0.015 },
        snes: { aspect: 1.42, body: "#a3a1a6", label: [0.17, 0.12, 0.66, 0.6], corner: 0.03, top: 0.07 },
        n64: { aspect: 1.4, body: "#77767d", label: [0.14, 0.16, 0.72, 0.6], corner: 0.03, top: 0.12 },
        gb: { aspect: 0.88, body: "#a9a8a4", label: [0.13, 0.26, 0.74, 0.56], corner: 0.03, top: 0.03 },
        gbc: { aspect: 0.88, body: "#3b3a44", label: [0.13, 0.26, 0.74, 0.56], corner: 0.03, top: 0.03 },
        gba: { aspect: 1.62, body: "#4b4a55", label: [0.1, 0.2, 0.8, 0.6], corner: 0.04, top: 0.06 },
        nds: { aspect: 0.94, body: "#29292e", label: [0.1, 0.12, 0.8, 0.62], corner: 0.04, top: 0.04 },
        genesis: { aspect: 1.26, body: "#26262a", label: [0.06, 0.1, 0.88, 0.6], corner: 0.02, top: 0.12 }
    })
    readonly property var shape: shapes[system] || shapes.snes
    readonly property real aspect: shape.aspect

    // The contacts, just showing underneath.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: parent.width * 0.76
        height: parent.height * 0.07
        color: "#2c4a3a"
        opacity: cart.contacts
        Row {
            anchors.fill: parent
            anchors.leftMargin: parent.width * 0.03
            anchors.rightMargin: parent.width * 0.03
            spacing: width * 0.022
            Repeater {
                model: 18
                delegate: Rectangle { width: (parent.width - 17 * parent.spacing) / 18; height: parent.height; color: "#d9b45c" }
            }
        }
    }

    Rectangle {
        id: body
        width: parent.width
        height: parent.height * 0.95
        color: cart.shape.body
        radius: cart.width * cart.shape.corner
        topLeftRadius: cart.width * cart.shape.top
        topRightRadius: cart.width * cart.shape.top

        // Moulded grips: down both sides, down one for the NES, across the top of
        // a Game Boy game.
        Repeater {
            model: ["snes", "n64"].includes(cart.system) ? [0.045, 0.085, 0.905, 0.945] : cart.system === "nes" ? [0.06, 0.12, 0.18, 0.24] : []
            delegate: Rectangle {
                required property real modelData
                x: body.width * modelData
                y: body.height * 0.16
                width: Math.max(1, body.width * 0.014)
                height: body.height * 0.72
                color: Qt.rgba(0, 0, 0, 0.24)
            }
        }
        Repeater {
            model: ["gb", "gbc"].includes(cart.system) ? [0.06, 0.1, 0.14] : []
            delegate: Rectangle {
                required property real modelData
                x: body.width * 0.2
                y: body.height * modelData
                width: body.width * 0.6
                height: Math.max(1, body.height * 0.014)
                color: Qt.rgba(0, 0, 0, 0.24)
            }
        }

        // Light from above.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.24) }
                GradientStop { position: 0.12; color: Qt.rgba(1, 1, 1, 0.04) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.3) }
            }
        }

        Rectangle {
            x: body.width * cart.shape.label[0]
            y: body.height * cart.shape.label[1]
            width: body.width * cart.shape.label[2]
            height: body.height * cart.shape.label[3]
            color: Qt.hsla(cart.hue / 360, 0.3, 0.86, 1)
            border.color: Qt.rgba(0, 0, 0, 0.35)
            border.width: Math.max(1, cart.width * 0.006)
            clip: true

            Text {
                visible: picture.status !== Image.Ready
                anchors.fill: parent
                anchors.margins: parent.width * 0.06
                text: cart.title
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Qt.hsla(cart.hue / 360, 0.34, 0.2, 1)
                font.family: "Noto Serif"
                font.pixelSize: Math.max(7, Math.round(cart.width * 0.075))
            }
            Image {
                id: picture
                anchors.fill: parent
                anchors.margins: parent.border.width
                source: cart.art === "" ? "" : "file://" + cart.art
                sourceSize.height: 760
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
            }
        }
    }
}
