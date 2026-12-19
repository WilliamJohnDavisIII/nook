import QtQuick

// A drawn cover for a game with no box art yet: the rough shape of what you'd
// have held for that system, in a colour that belongs to the title.
Item {
    id: cover
    property string title: ""
    property string system: "snes"
    property int hue: 200
    property real unit: 1

    readonly property var look: library.look(system)
    readonly property string form: look.form
    readonly property real aspect: look.coverAspect
    readonly property real paintedWidth: Math.min(width, height * aspect)
    readonly property real paintedHeight: paintedWidth / aspect
    readonly property color body: Qt.hsla(hue / 360, 0.26, theme.dark ? 0.27 : 0.42, 1)
    readonly property color edge: Qt.darker(body, 1.28)
    readonly property color paper: Qt.hsla(hue / 360, 0.3, 0.9, 1)

    Rectangle {
        id: box
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: cover.paintedWidth
        height: cover.paintedHeight
        radius: Math.min(6, theme.radius)
        color: cover.body

        // Cartridge: ridges along the top, and a paper label.
        Column {
            visible: cover.form === "cart-box"
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.05
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: parent.height * 0.022
            Repeater {
                model: 3
                delegate: Rectangle { width: box.width * 0.84; height: box.height * 0.018; color: cover.edge; opacity: 0.8 }
            }
        }

        // Jewel case: the hinge down the left side.
        Rectangle {
            visible: cover.form === "jewel"
            width: parent.width * 0.075
            height: parent.height
            color: cover.edge
        }

        // Tall case: a darker band across the top. White on a Wii case.
        Rectangle {
            visible: cover.form === "keep" || cover.form === "white-keep" || cover.form === "ds-case"
            width: parent.width
            height: parent.height * (cover.form === "ds-case" ? 0.08 : 0.1)
            radius: Math.min(6, theme.radius)
            color: cover.form === "white-keep" ? "#eef0f2" : cover.edge
        }

        // Small handheld box: the stripe down the side its label sat beside.
        Rectangle {
            visible: cover.form === "small-box"
            x: parent.width * 0.06
            width: parent.width * 0.09
            height: parent.height
            color: cover.edge
            opacity: 0.85
        }

        // UMD case: a slim band, and the little disc's window above the label.
        Rectangle {
            visible: cover.form === "umd-case"
            width: parent.width
            height: parent.height * 0.07
            color: cover.edge
        }
        Rectangle {
            visible: cover.form === "umd-case"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.14
            width: parent.width * 0.56
            height: width * 1.05
            radius: width * 0.2
            color: "transparent"
            border.color: cover.edge
            border.width: parent.width * 0.04
        }

        // Small disc: the ring you'd see through the case.
        Rectangle {
            visible: cover.form === "gc-keep"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.1
            width: parent.width * 0.62
            height: width
            radius: width / 2
            color: "transparent"
            border.color: cover.edge
            border.width: parent.width * 0.05
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.22
                height: width
                radius: width / 2
                color: cover.edge
            }
        }

        Rectangle {
            id: label
            readonly property real side: box.width * 0.07
            x: cover.form === "jewel" ? box.width * 0.13 : cover.form === "small-box" ? box.width * 0.2 : side
            width: box.width - x - side
            anchors.bottom: parent.bottom
            anchors.bottomMargin: side
            height: cover.form === "cart-box" ? box.height * (cover.aspect < 1 ? 0.5 : 0.6)
                  : cover.form === "small-box" || cover.form === "ds-case" ? box.height * 0.42
                  : box.height * 0.34
            color: cover.paper
            radius: Math.min(3, theme.radius)

            Text {
                anchors.fill: parent
                anchors.margins: parent.width * 0.07
                text: cover.title
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: 4
                verticalAlignment: Text.AlignBottom
                color: Qt.hsla(cover.hue / 360, 0.34, 0.2, 1)
                font.family: "Noto Serif"
                font.pixelSize: Math.max(10, Math.round(box.width * 0.078))
            }
        }
    }
}
