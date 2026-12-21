import QtQuick

// The printed side of a box: the console's own stock, its name at the head and
// the game's title running down, the way American boxes are lettered. Boxes
// that had no house colour take theirs from their cover.
Item {
    id: spine
    property string title: ""
    property string system: ""
    property string art: ""
    property real aspect: 1
    property color plain: "#444444"
    property bool sealed: false
    property real unit: 1

    readonly property var stocks: ({
        gb: { paper: "#b9bcc1", ink: "#2c2b7c", mark: "GAME BOY" },
        gbc: { paper: "#c2c5cb", ink: "#2c2b7c", mark: "GAME BOY COLOR" },
        gba: { paper: "#b4bac6", ink: "#1b1c2c", mark: "GAME BOY ADVANCE", cap: "#2f2b86" },
        nds: { paper: "#eceef0", ink: "#17181b", mark: "NINTENDO DS" },
        gc: { paper: "#131316", ink: "#f0f0f2", mark: "GAMECUBE", cap: "#3d378f" },
        wii: { paper: "#f1f3f4", ink: "#6a727b", mark: "Wii" },
        genesis: { paper: "#121214", ink: "#f2f2f2", mark: "SEGA GENESIS" },
        dreamcast: { paper: "#eceef0", ink: "#26272b", mark: "Dreamcast", markInk: "#dd5a17" },
        ps1: { paper: "#101012", ink: "#f2f2f2", mark: "PlayStation" },
        ps2: { paper: "#0f1014", ink: "#eef1f6", mark: "PlayStation 2" },
        psp: { paper: "#141416", ink: "#f0f0f0", mark: "PSP" },
        snes: { paper: "#111113", ink: "#f2f2f2", mark: "SUPER NINTENDO", markInk: "#d8232f" }
    })
    // Japanese Super Famicom boxes are much taller or wider, and each its own colour.
    readonly property bool house: stocks[system] !== undefined && !(system === "snes" && (aspect < 1.2 || aspect > 1.6))
    readonly property color own: art !== "" ? library.edgeColour(art) : plain
    readonly property bool pale: own.r * 0.3 + own.g * 0.59 + own.b * 0.11 > 0.55
    readonly property var stock: house ? stocks[system] : { paper: own, ink: pale ? "#1c1c1e" : "#f6f4ee", mark: "" }

    Rectangle { anchors.fill: parent; color: spine.stock.paper }
    Rectangle {
        visible: spine.stock.cap !== undefined
        width: parent.width
        height: parent.height * 0.045
        color: spine.stock.cap || "transparent"
    }

    // Laid out along the box, then stood on end with its head at the top.
    Item {
        width: spine.height
        height: spine.width
        x: spine.width
        transformOrigin: Item.TopLeft
        rotation: 90

        Text {
            id: mark
            x: parent.width * 0.07
            anchors.verticalCenter: parent.verticalCenter
            text: spine.stock.mark
            color: spine.stock.markInk || spine.stock.ink
            opacity: spine.stock.markInk ? 1 : 0.8
            font.family: "Liberation Sans"
            font.bold: true
            font.pixelSize: Math.max(4, Math.min(parent.height * 0.34, parent.width * 0.032))
        }
        Text {
            readonly property real start: mark.text === "" ? parent.width * 0.07 : mark.x + mark.width + parent.width * 0.05
            x: start
            width: parent.width * 0.95 - start
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: spine.title
            color: spine.stock.ink
            elide: Text.ElideRight
            maximumLineCount: 1
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Math.max(4, Math.round(parent.height * 0.3))
            font.family: "Liberation Sans"
            font.bold: true
            font.pixelSize: Math.max(5, Math.round(Math.min(parent.height * 0.58, parent.width * 0.075)))
        }
    }

    // Turned from the light, darkest where it goes away from you.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.42) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.16) }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: spine.sealed
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
            GradientStop { position: 0.12; color: Qt.rgba(1, 1, 1, 0.03) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.1) }
        }
    }
}
