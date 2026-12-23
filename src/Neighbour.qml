import QtQuick

// The shelf above or below, as you'd see it from here: the game you left it on, and those
// beside it. Its covers are in memory by the time you go there.
Item {
    id: neighbour
    property string shelfId: ""
    // The game it was left on.
    property string path: ""
    property real unit: 1
    property RoomLight light
    property real cell: 358 * unit
    property real spot: 869 * unit
    readonly property var glimpse: shelfId === "" ? null : seen
    property var seen: null
    readonly property var game: glimpse && glimpse.games.length > 0 ? glimpse.games[glimpse.at] : null
    readonly property int count: glimpse ? glimpse.count : 0

    // Its cards say what's there straight away; the boxes follow.
    function glance() { seen = shelfId === "" ? null : library.glimpse(shelfId, path, 2) }
    function look() {
        glance()
        games.clear()
        if (!seen)
            return
        for (const game of seen.games)
            games.append(game)
        row.currentIndex = seen.at
    }
    // Not in the middle of anything that moves.
    function soon() { glance(); later.restart() }
    Timer { id: later; interval: 60; onTriggered: neighbour.look() }
    onShelfIdChanged: soon()
    onPathChanged: soon()
    Component.onCompleted: look()
    Connections {
        target: library
        function onListChanged() { neighbour.soon() }
        function onArtChanged() { neighbour.soon() }
    }

    ListModel { id: games; dynamicRoles: true }
    ListView {
        id: row
        width: parent.width
        height: 474 * neighbour.unit
        orientation: ListView.Horizontal
        model: games
        interactive: false
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: neighbour.spot - neighbour.cell / 2
        preferredHighlightEnd: neighbour.spot + neighbour.cell / 2
        highlightMoveDuration: 0
        delegate: GameCard {
            width: neighbour.cell
            height: row.height
            enabled: false
            light: neighbour.light
            place: (x - row.contentX + width / 2) / neighbour.unit
            unit: neighbour.unit
            reducedMotion: true
        }
    }
}
