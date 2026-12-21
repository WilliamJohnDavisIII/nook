import QtQuick

// The shelf above or below the one you're on, seen from where you stand: its
// name, and the first few boxes as flat covers on a faint line. Quiet enough to
// read past, there so you always know what's next. Clicking it goes there.
Item {
    id: peek
    property string shelfId: ""
    property real unit: 1
    property real coverHeight: 60
    property bool reducedMotion: false
    // Which way it lies from where you are: "↑" or "↓".
    property string arrow: ""
    signal chosen(string id)

    readonly property var info: library.shelves.find(s => s.id === peek.shelfId)
    property var games: []
    function refresh() { games = shelfId === "" ? [] : library.peek(shelfId, 14) }
    onShelfIdChanged: refresh()
    Component.onCompleted: refresh()
    Connections {
        target: library
        function onListChanged() { peek.refresh() }
        function onArtChanged() { peek.refresh() }
    }

    // A long shelf stops where its line does.
    clip: true
    visible: opacity > 0
    opacity: shelfId === "" ? 0 : hover.containsMouse ? 0.72 : 0.46
    Behavior on opacity { enabled: !peek.reducedMotion; NumberAnimation { duration: 200 } }

    Column {
        id: name
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8 * peek.unit
        width: 230 * peek.unit
        spacing: 2 * peek.unit

        Text {
            width: parent.width
            elide: Text.ElideRight
            text: peek.info ? (peek.arrow === "" ? "" : peek.arrow + "  ") + peek.info.label : ""
            color: theme.foreground
            font.pixelSize: Math.round(17 * peek.unit)
        }
        Text {
            text: peek.info ? qsTr("%n games", "", peek.info.count) : ""
            color: theme.foreground
            opacity: 0.7
            font.pixelSize: Math.round(13 * peek.unit)
        }
    }

    Row {
        id: covers
        anchors.left: name.right
        anchors.leftMargin: 24 * peek.unit
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2 * peek.unit
        spacing: 12 * peek.unit

        Repeater {
            model: peek.games
            delegate: Rectangle {
                required property var modelData
                readonly property real aspect: art.status === Image.Ready && art.implicitHeight > 0
                                               ? art.implicitWidth / art.implicitHeight
                                               : library.look(modelData.system).coverAspect
                anchors.bottom: parent.bottom
                height: peek.coverHeight
                width: height * aspect
                radius: 2 * peek.unit
                color: Qt.hsla(modelData.hue / 360, 0.32, theme.dark ? 0.32 : 0.62, 1)

                Image {
                    id: art
                    anchors.fill: parent
                    source: modelData.art ? "file://" + modelData.art : ""
                    sourceSize.height: Math.ceil(peek.coverHeight * 2)
                    asynchronous: true
                    fillMode: Image.Stretch
                    smooth: true
                }
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.max(1, peek.unit)
        color: theme.foreground
        opacity: 0.4
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: peek.chosen(peek.shelfId)
    }
}
