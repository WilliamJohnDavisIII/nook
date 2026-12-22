import QtQuick

// The printed side of a box, laid out the way each console's American boxes
// really were: which end the logo's at, what's the console's own colour and what's
// the game's. Nothing here is about any one game. The title and the cover's
// colours fill it in, so every game has one, with a cover or without.
Item {
    id: spine
    property string title: ""
    property string system: ""
    property string art: ""
    property real aspect: 1
    property color plain: "#444444"
    property bool sealed: false
    property real unit: 1

    // Places run along the box from its head, as shares of its length; sizes across
    // it are shares of its depth.
    //   paper   the stock, or none to take the cover's colour
    //   head    a band of the console's own at the top: how long, and its colour
    //   foot    the same at the bottom
    //   marks   logos: picture, middle, size across, and whether it stands upright
    //   words   where the title goes, and how big across at most
    //   ink     its colour: a colour, "ink" for plain, "accent" for the cover's strongest
    readonly property var kinds: ({
        // The game's own colours from end to end, with no console name.
        nes: { words: [0.07, 0.86], size: 0.56, ink: "accent", loud: true, two: true },
        gbc: { words: [0.07, 0.86], size: 0.5, ink: "accent", two: true },
        gba: { words: [0.07, 0.86], size: 0.5, ink: "accent", two: true },
        snes: { paper: "#111113", words: [0.06, 0.72], size: 0.5, ink: "accent", loud: true, two: true,
                marks: [["snes", 0.855, 1.0]] },
        sfc: { words: [0.05, 0.93], size: 0.36, ink: "ink", famicom: true },
        n64: { paper: "#151517", glow: true, words: [0.06, 0.74], size: 0.48, ink: "accent", loud: true, two: true,
               marks: [["n64", 0.87, 0.74]] },
        gb: { head: [0.335, "#bfc1c6"], words: [0.375, 0.95], size: 0.46, ink: "accent", loud: true, two: true,
              marks: [["gb", 0.168, 0.28]] },
        nds: { head: [0.285, "#f3f3f4"], words: [0.325, 0.95], size: 0.44, ink: "ink", two: true,
               marks: [["nds", 0.145, 0.3]] },
        // Red with stripes from 1993; before that, black with a grid.
        genesis: { paper: "#e0080f", stripes: true, words: [0.06, 0.56], size: 0.46, ink: "#f6f4f2", loud: true, two: true,
                   marks: [["genesis", 0.775, 0.38]] },
        genesisEarly: { paper: "#0b0c0e", grid: true, words: [0.06, 0.58], size: 0.42, ink: "#f4f4f4", loud: true, two: true,
                        marks: [["genesis-badge", 0.78, 0.44]] },
        dreamcast: { paper: "#f4f4f5", words: [0.3, 0.94], size: 0.58, ink: "#23409a",
                     marks: [["dreamcast", 0.135, 0.42]] },
        ps1: { paper: "#0c0c0e", words: [0.18, 0.93], size: 0.6, ink: "#f4f4f4", light: true, start: true, region: true },
        ps2: { head: [0.275, "#0c0d10"], words: [0.31, 0.95], size: 0.6, ink: "ink",
               marks: [["ps", 0.04, 0.72, true], ["ps2", 0.17, 0.42]] },
        psp: { head: [0.27, "#0d0d0f"], words: [0.3, 0.95], size: 0.58, ink: "ink", start: true,
               marks: [["ps", 0.045, 0.6, true], ["psp", 0.172, 0.34]] },
        gc: { foot: [0.3, "#0c0c0e"], words: [0.04, 0.67], size: 0.62, ink: "ink", loud: true,
              marks: [["gc", 0.855, 0.6]] },
        wii: { paper: "#f5f6f6", words: [0.2, 0.95], size: 0.62, ink: "accent", loud: true,
               marks: [["wii", 0.09, 0.56]] }
    })
    // Japanese Super Famicom boxes are much taller or wider, and each its own colour.
    readonly property bool famicom: system === "snes" && (aspect < 1.2 || aspect > 1.6)
    readonly property color edge: art !== "" ? library.edgeColour(art) : plain
    readonly property bool early: system === "genesis" && art !== "" && !(edge.r > 0.45 && edge.r > edge.g * 2 && edge.r > edge.b * 2)
    readonly property string kindName: famicom ? "sfc" : early ? "genesisEarly" : system
    readonly property var kind: kinds[kindName] || kinds.nes

    readonly property var printed: art === "" ? ({})
                                              : kind.paper ? library.printed(art, system, kind.paper) : library.printed(art, system)
    readonly property color paper: kind.paper || (famicom ? edge : printed.paper || plain)
    readonly property bool pale: paper.r * 0.3 + paper.g * 0.59 + paper.b * 0.11 > 0.58
    readonly property color plainInk: pale ? "#1b1b1e" : "#f6f4ee"
    readonly property color ink: kind.ink === "accent" ? printed.accent || plainInk
                                                      : kind.ink === "ink" ? (famicom ? plainInk : printed.ink || plainInk) : kind.ink

    Rectangle { anchors.fill: parent; color: spine.paper }

    // Laid out along the box, then stood on end with its head at the top.
    Item {
        id: flat
        width: spine.height
        height: spine.width
        x: spine.width
        transformOrigin: Item.TopLeft
        rotation: 90
        clip: true

        // The cover's colour coming up out of the black.
        Rectangle {
            visible: spine.kind.glow === true && spine.printed.paper !== undefined
            width: parent.width * 0.72
            height: parent.height
            opacity: 0.6
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.4; color: spine.printed.paper || "transparent" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        Repeater {
            model: spine.kind.stripes ? 7 : 0
            delegate: Rectangle {
                required property int index
                x: flat.width * (index * 0.165 - 0.04)
                y: -flat.height
                width: flat.width * 0.075
                height: flat.height * 3
                rotation: 30
                color: "#ab040a"
                antialiasing: true
            }
        }
        Repeater {
            model: spine.kind.grid ? 29 : 0
            delegate: Rectangle {
                required property int index
                x: flat.width * (index + 0.5) / 29
                width: Math.max(1, spine.unit)
                height: flat.height
                color: "#2b3b42"
            }
        }
        Repeater {
            model: spine.kind.grid ? 4 : 0
            delegate: Rectangle {
                required property int index
                y: flat.height * (index + 0.5) / 4
                width: flat.width
                height: Math.max(1, spine.unit)
                color: "#2b3b42"
            }
        }
        Rectangle {
            visible: spine.kind.head !== undefined
            width: parent.width * (visible ? spine.kind.head[0] : 0)
            height: parent.height
            color: visible ? spine.kind.head[1] : "transparent"
        }
        Rectangle {
            visible: spine.kind.foot !== undefined
            x: parent.width - width
            width: parent.width * (visible ? spine.kind.foot[0] : 0)
            height: parent.height
            color: visible ? spine.kind.foot[1] : "transparent"
        }

        Repeater {
            model: spine.kind.marks || []
            delegate: Image {
                required property var modelData
                source: "spines/" + modelData[0] + ".png"
                height: flat.height * modelData[2]
                width: implicitHeight > 0 ? height * implicitWidth / implicitHeight : 0
                x: flat.width * modelData[1] - width / 2
                y: (flat.height - height) / 2
                rotation: modelData[3] ? -90 : 0
                smooth: true
                mipmap: true
            }
        }

        // Which half of the world a PlayStation game is for, in its little frame.
        Rectangle {
            visible: spine.kind.region === true
            x: parent.width * 0.035
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * 0.105
            height: parent.height * 0.32
            color: "#f2f2f2"
            Text {
                anchors.fill: parent
                anchors.margins: parent.height * 0.08
                text: "NTSC U/C"
                color: "#0c0c0e"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.Fit
                minimumPixelSize: 2
                font { family: "Liberation Sans"; bold: true; pixelSize: 40 }
            }
        }

        Text {
            visible: spine.kind.famicom === true
            x: parent.width * 0.05
            y: parent.height * 0.08
            width: parent.width * 0.55
            height: parent.height * 0.36
            text: "SUPER FAMICOM"
            color: spine.plainInk
            verticalAlignment: Text.AlignVCenter
            fontSizeMode: Text.Fit
            minimumPixelSize: 3
            font { family: "Liberation Sans"; bold: true; pixelSize: 200 }
        }

        Column {
            id: words
            readonly property var parts: library.printedTitle(spine.title)
            // Deep boxes had room for what follows the name on a line of its own.
            readonly property bool stacked: spine.kind.two === true && parts.length > 1
            readonly property real room: flat.width * (spine.kind.words[1] - spine.kind.words[0])
            readonly property int side: spine.kind.start || spine.kind.famicom ? Text.AlignLeft : Text.AlignHCenter
            function cased(words) { return spine.kind.loud ? words.toUpperCase() : words }

            x: flat.width * spine.kind.words[0]
            y: spine.kind.famicom ? flat.height * 0.52 : (flat.height - height) / 2

            Text {
                width: words.room
                height: flat.height * (words.stacked ? spine.kind.size * 0.86 : wraps ? 0.8 : spine.kind.size)
                // A long name with nothing to split it at takes two lines where they fit.
                readonly property bool wraps: spine.kind.two === true && !words.stacked && spine.title.length > 20
                text: words.cased(words.stacked ? words.parts[0] : words.parts.join(": "))
                color: spine.ink
                horizontalAlignment: words.side
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.Fit
                minimumPixelSize: Math.max(4, Math.round(font.pixelSize * 0.5))
                wrapMode: wraps ? Text.WordWrap : Text.NoWrap
                maximumLineCount: wraps ? 2 : 1
                elide: Text.ElideRight
                lineHeight: 0.9
                font { family: "Liberation Sans"; bold: !spine.kind.light; pixelSize: Math.max(5, Math.round(flat.height * spine.kind.size * 0.86)) }
            }
            Text {
                // What follows the name, smaller.
                visible: words.stacked
                width: words.room
                height: flat.height * spine.kind.size * 0.56
                text: visible ? words.cased(words.parts[1]) : ""
                color: spine.kind.ink === "accent" ? spine.printed.ink || spine.plainInk : spine.ink
                horizontalAlignment: words.side
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.Fit
                minimumPixelSize: Math.max(4, Math.round(font.pixelSize * 0.6))
                elide: Text.ElideRight
                font { family: "Liberation Sans"; bold: true; pixelSize: Math.max(4, Math.round(flat.height * spine.kind.size * 0.46)) }
            }
        }
    }

    // Turned from the light, darkest where it goes away from you.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.36) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.12) }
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
