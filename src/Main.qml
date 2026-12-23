import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Effects
import QtMultimedia
import "room/things.js" as Things

ApplicationWindow {
    id: win
    width: 1280
    height: 800
    minimumWidth: 800
    minimumHeight: 520
    title: "Nook"
    color: theme.background

    // Hidden while a game runs, so the emulator gets the whole machine.
    visibility: launcher.running ? Window.Hidden : startWindowed ? Window.Windowed : Window.FullScreen

    Material.theme: theme.dark ? Material.Dark : Material.Light
    Material.accent: theme.accent
    Material.foreground: theme.foreground
    Material.roundedScale: theme.radius

    readonly property real u: Math.max(0.5, Math.min(width / 1600, height / 1000))
    readonly property bool still: preferences.reducedMotion
    readonly property string serif: "Noto Serif"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property string confirmButton: gamepad.nintendoLayout ? "east" : "south"
    readonly property string backButton: gamepad.nintendoLayout ? "south" : "east"

    property string overlay: ""
    readonly property bool lampOn: preferences.lampOn
    // The cat's shelf. It's never seen to move: it was simply there when you came in.
    property string catShelf: ""
    function letCatChoose() {
        const ids = library.shelves.map(s => s.id)
        if (ids.length > 0)
            catShelf = Math.random() < 0.4 ? library.shelf : ids[Math.floor(Math.random() * ids.length)]
    }
    property string selectedPath: ""
    // Where you were on each shelf, so going back finds the same game.
    property var selections: ({})
    onSelectedPathChanged: if (!searching && library.shelf !== "" && selectedPath !== "") selections[library.shelf] = selectedPath

    // Searching: the shelf holds whatever matches, from every console. With a
    // controller there are three rows to be on, top to bottom: the letters,
    // the games, and the consoles that match.
    property bool searching: false
    property string searchZone: "games"
    property bool searchKeys: false
    property int keyIndex: 0
    property int consoleIndex: 0
    // The drawer is fading, and the game is about to start.
    property bool launching: false
    // The game is being loaded: out of its box, and into its console.
    readonly property bool loading: ritual.busy
    // What's heard in the room: rain, music or quiet.
    readonly property string roomSound: preferences.roomSound
    readonly property bool roomHeard: settled && !launcher.running && !launching
    onRoomHeardChanged: listen()
    onRoomSoundChanged: listen()
    function listen() { sounds.setRoom(roomHeard && roomSound === "rain" ? "rain" : "") }
    // The tags with the buttons on them stay out until you put them away. One is always there,
    // and says how to get the rest: press it for the tags, again for all there is, and again
    // to put them away.
    readonly property bool hinting: preferences.hintsShown
    readonly property bool hintsHeld: inHand || searching
    function help() {
        if (overlay === "help") {
            overlay = ""
            if (!hintsHeld)
                preferences.hintsShown = false
        } else if (hinting || hintsHeld) {
            overlay = "help"
        } else {
            preferences.hintsShown = true
        }
    }
    // A box is in your hand, turned over to its card. With several discs, left and
    // right move between them.
    property bool inHand: false
    property int pickedDisc: 0
    property var handGame: ({})
    // What's being played, and from which disc. -1 for the one it was left on.
    property string playingPath: ""
    property int playingDisc: -1
    // Confirm is down, on whatever it was pressed.
    property bool confirmDown: false
    // A press that came while a shelf was sliding away, kept for when it's gone.
    property var waiting: null
    property string toast: ""
    property string now: Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))

    // Nothing shows until the window has reached its final size. The compositor
    // can hand us other sizes first, and everything here scales with the window,
    // so showing those would make the whole drawer jump.
    property bool settled: false
    readonly property bool atFinalSize: startWindowed || (width === Screen.width && height === Screen.height)
    onAtFinalSizeChanged: if (atFinalSize) settle.restart()
    Timer {
        id: settle
        interval: 40
        running: win.atFinalSize
        onTriggered: win.settled = true
    }
    // If the compositor never gives us the whole screen, still show up.
    Timer { interval: 1500; running: true; onTriggered: win.settled = true }

    readonly property var current: shelf.currentItem

    function playedText(ms, sealed) {
        // Played in RetroArch, before Nook was keeping count.
        if (!ms)
            return sealed ? qsTr("Not played yet") : qsTr("Played a while ago")
        const hours = Math.floor((Date.now() - ms) / 3600000)
        if (hours < 1)
            return qsTr("Played just now")
        if (hours < 24)
            return qsTr("Played %n hours ago", "", hours)
        return qsTr("Played %n days ago", "", Math.floor(hours / 24))
    }

    // The same without saying "played", for beside the words "Last played".
    function agoText(ms, sealed) {
        if (!ms)
            return sealed ? qsTr("Never") : qsTr("A while ago")
        const hours = Math.floor((Date.now() - ms) / 3600000)
        return hours < 1 ? qsTr("Just now") : hours < 24 ? qsTr("%n hours ago", "", hours)
                                            : qsTr("%n days ago", "", Math.floor(hours / 24))
    }

    function move(delta) {
        if (library.count === 0)
            return
        const next = (shelf.currentIndex + delta + library.count) % library.count
        // Going off one end, the shelf drifts away and the other end drifts in.
        // Scrolling there would rush past every game in between.
        if (Math.abs(next - shelf.currentIndex) > 1 && !still) {
            wrapTarget = next
            wrapDirection = delta
            playShelf()
            wrapAround.restart()
            return
        }
        shelf.currentIndex = next
        selectedPath = library.gameAt(shelf.currentIndex).path
        if (library.count > 1)
            playMove()
    }

    function runWaiting() {
        const press = waiting
        waiting = null
        if (press)
            act(press.name, press.byPad)
    }

    property int wrapTarget: 0
    property int wrapDirection: 1
    // The shelf is on its way out, and what's on it is about to change.
    property bool wrapLeaving: false
    // Jumping there, not travelling.
    property bool wrapJumping: false

    SequentialAnimation {
        id: wrapAround
        PropertyAction { target: win; property: "wrapLeaving"; value: true }
        ParallelAnimation {
            NumberAnimation { target: shelf; property: "opacity"; to: 0; duration: 170; easing.type: Easing.InCubic }
            NumberAnimation { target: shelfDrift; property: "x"; to: -win.wrapDirection * 70 * win.u; duration: 170; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                if (win.wrapTarget < library.count) {
                    win.wrapJumping = true
                    shelf.currentIndex = win.wrapTarget
                    shelf.positionViewAtIndex(win.wrapTarget, ListView.Center)
                    win.wrapJumping = false
                    win.selectedPath = library.gameAt(win.wrapTarget).path
                }
                shelfDrift.x = win.wrapDirection * 70 * win.u
                win.wrapLeaving = false
                Qt.callLater(win.runWaiting)
            }
        }
        ParallelAnimation {
            NumberAnimation { target: shelf; property: "opacity"; to: 1; duration: 340; easing.type: Easing.OutCubic }
            NumberAnimation { target: shelfDrift; property: "x"; to: 0; duration: 340; easing.type: Easing.OutCubic }
        }
    }

    function pickUp() {
        if (library.count === 0)
            return
        handGame = library.gameAt(shelf.currentIndex)
        pickedDisc = handGame.lastDisc
        inHand = true
        sounds.play("lift")
        flipSound.restart()
        gamepad.rumble(0, 0.25, 30)
    }

    function putDown() {
        inHand = false
        sounds.play("flip")
    }

    Timer { id: flipSound; interval: 150; onTriggered: if (win.inHand) sounds.play("flip") }

    // How far over the box is turned.
    readonly property real close: Math.max(0, turned * 2 - 1)
    property real turned: inHand ? 1 : 0
    Behavior on turned { enabled: !win.still; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }

    function toggleFavourite() {
        if (library.count === 0)
            return
        const game = library.gameAt(shelf.currentIndex)
        const now = library.toggleFavourite(game.path)
        sounds.play(now ? "lift" : "flip")
        gamepad.rumble(0, 0.3, 35)
        if (!inHand)
            say(now ? qsTr("%1 is a favourite").arg(game.title) : qsTr("%1 isn't a favourite any more").arg(game.title))
        else
            handGame = library.gameAt(shelf.currentIndex)
    }

    function restoreSelection() {
        if (library.count === 0)
            return
        const found = library.indexOfPath(searching ? selectedPath : selections[library.shelf] || "")
        const row = found >= 0 ? found : 0
        const moved = row !== shelf.currentIndex
        shelf.currentIndex = row
        selectedPath = library.gameAt(row).path
        // While typing, a game that's still the one you're on stays put.
        if (!searching || moved)
            shelf.positionViewAtIndex(row, ListView.Center)
    }

    function play() {
        if (library.count === 0 || launching || loading)
            return
        const game = library.gameAt(shelf.currentIndex)
        const disc = inHand && game.discs > 1 ? pickedDisc : -1
        // Asked first: no show for a game that can't start.
        if (!launcher.ready(game.system, library.launchPathFor(game.path, disc)))
            return
        playingPath = game.path
        playingDisc = disc
        inHand = false
        if (still) {
            launching = true
            startGame()
            return
        }
        ritual.start(game, game.sealed)
    }

    function startGame() {
        const game = library.gameAt(library.indexOfPath(playingPath))
        if (!game.path) {
            launching = false
            ritual.comeBack()
            return
        }
        const file = library.launchPathFor(game.path, playingDisc)
        if (playingDisc >= 0 && ["ps1", "dreamcast"].includes(game.system))
            launcher.startOnDisc(file, playingDisc, game.discFiles[playingDisc], game.system)
        if (!launcher.launch(game.system, file)) {
            launching = false
            ritual.comeBack()
        }
    }

    function say(text) {
        toast = text
        toastTimer.restart()
    }

    function nextSound() {
        preferences.roomSound = preferences.nextRoomSound()
        say({ rain: qsTr("Rain on the window"), music: qsTr("Your music"), quiet: qsTr("Quiet") }[roomSound])
    }

    function switchLamp() {
        sounds.play(lampOn ? "lampoff" : "lampon")
        gamepad.rumble(0, 0.3, 25)
        preferences.lampOn = !preferences.lampOn
    }

    // Up or down the bookcase. Every shelf looks out from the same place, so going to one is
    // the whole bookcase moving: what was here goes as a picture of itself, and the shelf that
    // comes is the real one. After the last shelf comes the first. With only one, it nudges.
    property string shelfTarget: ""
    property int shelfDirection: 1
    // On the way, and not yet near enough for another press to count.
    property bool shelfLeaving: false
    readonly property real shelfTravel: 748.8 * u
    // How far the bookcase is from where it'll rest, in shelves, and the consoles in cubbyholes.
    property real slide: 0
    property real turn: 0
    // Where the picture of the last shelf is, from the one that's coming.
    property real ghostAt: 0
    readonly property bool travelling: ghost.sourceItem !== null && !ghostWait.running && glide.running
    onSlideChanged: {
        if (shelfLeaving && !ghostWait.running && Math.abs(slide) < 0.14) {
            shelfLeaving = false
            Qt.callLater(runWaiting)
        }
    }

    function goToShelf(target, direction) {
        if (target === "" || target === library.shelf) {
            // Holding the stick shouldn't rattle it.
            if (nudge.running || glide.running)
                return
            gamepad.rumble(0.45, 0, 45)
            sounds.play("creak")
            shelfDirection = direction
            nudge.restart()
            return
        }
        shelfTarget = target
        shelfDirection = direction
        playShelf()
        gamepad.rumble(0, 0.22, 25)
        if (still) {
            library.shelf = target
            restoreSelection()
            return
        }
        nudge.stop()
        shelfLeaving = true
        // Its own part of the bookcase and no more: from under the drawer above it to under its
        // own. The shelf that's coming brings the rest.
        ghost.from = direction > 0 ? 0 : 131 * u
        ghost.to = direction > 0 ? 880 * u : stage.height
        ghost.sourceItem = stage
        ghost.scheduleUpdate()
        ghostWait.restart()
    }

    // The picture's taken: the shelf itself can change.
    function swapShelf() {
        if (!ghostWait.running)
            return
        ghostWait.stop()
        const ids = library.shelves.map(s => s.id), from = ids.indexOf(library.shelf)
        inHand = false
        library.shelf = shelfTarget
        restoreSelection()
        ghostAt = -shelfDirection
        slide = slide + shelfDirection
        // The consoles go the same way, past the end of the row and round if it comes to that.
        // Too few to go round, and the column runs back to the other end.
        let far = ids.indexOf(library.shelf) - from
        if (cubbies.ring && far * shelfDirection < 0)
            far += shelfDirection * ids.length
        turn = turn + far
        glide.restart()
    }
    // In case the picture never comes.
    Timer { id: ghostWait; interval: 90; onTriggered: { start(); win.swapShelf() } }

    function goToShelfId(id) {
        const order = library.shelves.map(s => s.id)
        let far = order.indexOf(id) - order.indexOf(library.shelf)
        // The short way round.
        if (cubbies.ring && Math.abs(far) > order.length / 2)
            far = -far
        goToShelf(id, far > 0 ? 1 : -1)
    }

    ParallelAnimation {
        id: glide
        NumberAnimation { target: win; property: "slide"; to: 0; duration: 480; easing.type: Easing.OutQuart }
        NumberAnimation { target: win; property: "turn"; to: 0; duration: 480; easing.type: Easing.OutQuart }
        onFinished: ghost.sourceItem = null
    }

    SequentialAnimation {
        id: nudge
        NumberAnimation { target: win; property: "slide"; to: -win.shelfDirection * 0.016; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: win; property: "slide"; to: 0; duration: 240; easing.type: Easing.OutBack }
    }

    function openSearch(byPad) {
        if (library.total === 0)
            return
        inHand = false
        searchKeys = byPad
        searchZone = byPad ? "keys" : "games"
        keyIndex = 0
        consoleIndex = 0
        field.text = ""
        searching = true
        library.searching = true
        field.forceActiveFocus()
        playShelf()
    }

    function closeSearch() {
        if (!searching)
            return
        inHand = false
        searching = false
        library.searching = false
        field.text = ""
    }

    function typeKey(key) {
        if (key === "delete")
            field.text = field.text.slice(0, -1)
        else
            field.text += key === "space" ? " " : key
        playMove()
    }

    // Leaves the search for the shelf a game or a console lives on.
    function leaveSearchFor(shelfId, path) {
        if (path !== "")
            selections[shelfId] = path
        closeSearch()
        if (shelfId === library.shelf)
            Qt.callLater(restoreSelection)
        else
            goToShelfId(shelfId)
    }

    function searchAct(name, byPad) {
        const hits = library.searchConsoles.length
        // Using the pad brings the letters out, even if a keyboard opened the search.
        if (byPad && !searchKeys)
            searchKeys = true
        switch (name) {
        case "back":
        case "search": closeSearch(); playShelf(); return
        case "music": nextSound(); return
        case "help": help(); return
        }
        if (searchZone === "keys") {
            const keys = letters.all.length
            switch (name) {
            case "left": keyIndex = (keyIndex - 1 + keys) % keys; playMove(); break
            case "right": keyIndex = (keyIndex + 1) % keys; playMove(); break
            case "play": typeKey(letters.all[keyIndex]); break
            case "pickUp": typeKey("delete"); break
            case "shelfUp":
                if (keyIndex >= letters.across) { keyIndex -= letters.across; playMove() }
                else if (library.count > 0) { searchZone = "games"; playShelf() }
                break
            case "shelfDown":
                if (keyIndex < letters.across) { keyIndex += letters.across; playMove() }
                else if (hits > 0) { searchZone = "consoles"; playShelf() }
                break
            }
            return
        }
        if (searchZone === "consoles") {
            switch (name) {
            case "left": consoleIndex = (consoleIndex - 1 + hits) % hits; playMove(); break
            case "right": consoleIndex = (consoleIndex + 1) % hits; playMove(); break
            case "play": leaveSearchFor(library.searchConsoles[consoleIndex].id, ""); break
            case "shelfUp":
                if (searchKeys) searchZone = "keys"
                else if (library.count > 0) searchZone = "games"
                else break
                playShelf()
                break
            }
            return
        }
        switch (name) {
        case "left": move(-1); break
        case "right": move(1); break
        case "play": play(); break
        case "pickUp": pickUp(); break
        case "shelfDown":
            if (searchKeys) { searchZone = "keys"; playShelf() }
            else if (hits > 0) { searchZone = "consoles"; playShelf() }
            break
        case "familyPrevious":
        case "familyNext":
            if (library.count > 0) {
                const game = library.gameAt(shelf.currentIndex)
                leaveSearchFor(game.system, game.path)
            }
            break
        }
    }

    function act(name, byPad) {
        if (launcher.running)
            return
        if (name === "play")
            confirmDown = true
        if (loading) {
            if (name === "play")
                ritual.press()
            else if (name === "back" && ritual.cancel())
                sounds.play("flip")
            return
        }
        if (launching)
            return
        // Mid-slide there's no shelf to act on yet. The latest press waits for it.
        if (wrapLeaving || shelfLeaving) {
            waiting = { name: name, byPad: byPad }
            return
        }
        if (overlay === "quit") {
            if (name === "play")
                Qt.quit()
            else if (name === "back")
                overlay = ""
            return
        }
        if (overlay === "help" && name === "help") {
            help()
            return
        }
        if (overlay !== "") {
            if (name === "play" || name === "back" || name === "help") {
                overlay = ""
                launcher.clearError()
            }
            return
        }
        if (name === "lamp") {
            switchLamp()
            return
        }
        if (inHand) {
            const discs = handGame.discs
            switch (name) {
            case "left":
            case "right": {
                const step = name === "left" ? -1 : 1
                if (discs > 1) {
                    pickedDisc = (pickedDisc + step + discs) % discs
                    playMove()
                } else {
                    inHand = false
                    move(step)
                }
                break
            }
            case "play": play(); break
            case "back":
            case "pickUp": putDown(); break
            case "favourite":
            case "music": toggleFavourite(); break
            case "help": help(); break
            }
            return
        }
        if (searching) {
            searchAct(name, !!byPad)
            return
        }
        switch (name) {
        case "pickUp": pickUp(); break
        case "favourite": toggleFavourite(); break
        case "left": move(-1); break
        case "right": move(1); break
        case "shelfUp": goToShelf(library.shelfAfter(-1), -1); break
        case "shelfDown": goToShelf(library.shelfAfter(1), 1); break
        case "familyPrevious": goToShelf(library.familyShelfAfter(-1), -1); break
        case "familyNext": goToShelf(library.familyShelfAfter(1), 1); break
        case "play": play(); break
        case "back": overlay = "quit"; break
        case "music": nextSound(); break
        case "help": help(); break
        case "search": openSearch(!!byPad); break
        }
    }

    Timer { id: toastTimer; interval: 3200; onTriggered: win.toast = "" }

    Timer {
        interval: 20000
        running: !launcher.running
        repeat: true
        triggeredOnStart: true
        onTriggered: win.now = Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat))
    }

    Connections {
        target: library
        function onSearchChanged() {
            // The list changes a row at a time while you type, so the game you
            // were on is still there unless it stopped matching.
            Qt.callLater(win.restoreSelection)
            const hits = library.searchConsoles.length
            win.consoleIndex = Math.max(0, Math.min(win.consoleIndex, hits - 1))
            if (win.searchZone === "consoles" && hits === 0)
                win.searchZone = library.count > 0 || !win.searchKeys ? "games" : "keys"
            else if (win.searchZone === "games" && library.count === 0 && win.searchKeys)
                win.searchZone = "keys"
        }
        function onModelReset() {
            win.inHand = false
            wrapAround.stop()
            win.wrapLeaving = false
            shelf.opacity = 1
            shelfDrift.x = 0
            Qt.callLater(win.restoreSelection)
        }
    }

    Connections {
        target: launcher
        function onRunningChanged() {
            if (!launcher.running) {
                win.launching = false
                win.confirmDown = false
                ritual.comeBack()
                win.letCatChoose()
                win.requestActivate()
                Qt.callLater(win.restoreSelection)
            }
        }
        function onOpened() { library.markPlayed(win.playingPath, win.playingDisc) }
        function onPlayed(seconds) { library.addPlayTime(win.playingPath, seconds) }
        function onLastErrorChanged() {
            if (launcher.lastError !== "")
                win.overlay = "error"
        }
    }

    Connections {
        target: gamepad
        function onAction(name) {
            if (name === "exitGame")
                launcher.stop()
            else
                win.act(name, true)
        }
        function onConfirmReleased() { win.confirmDown = false }
    }

    Component.onCompleted: { letCatChoose(); Qt.callLater(restoreSelection) }

    // While searching the keyboard types, so the search field takes the keys.
    Shortcut { sequences: ["Left", "H"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("left") }
    Shortcut { sequences: ["Right", "L"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("right") }
    Shortcut { sequence: "Shift+Tab"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("familyPrevious") }
    Shortcut { sequence: "Tab"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("familyNext") }
    Shortcut { sequences: ["Up", "K"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("shelfUp") }
    Shortcut { sequences: ["Down", "J"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("shelfDown") }
    Shortcut { sequences: ["Return", "Enter", "Space"]; autoRepeat: false; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("play") }
    Shortcut { sequence: "Esc"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("back") }
    Shortcut { sequence: "D"; autoRepeat: false; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("pickUp") }
    Shortcut { sequence: "F"; autoRepeat: false; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("favourite") }
    Shortcut { sequence: "N"; autoRepeat: false; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("lamp") }
    Shortcut { sequence: "M"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("music") }
    // A question mark is Shift and / on most keyboards, and Qt may see it as both. It's one press.
    Shortcut {
        sequences: ["?", "Shift+/", "F1"]
        autoRepeat: false
        enabled: !win.searching
        context: Qt.ApplicationShortcut
        onActivated: win.act("help")
        onActivatedAmbiguously: win.act("help")
    }
    Shortcut { sequences: ["/", "Ctrl+F"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("search") }
    Shortcut { sequence: "Q"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: Qt.quit() }

    // A soft ring between games, and a deeper one between shelves. They ring
    // for longer than it takes to scroll, so they overlap rather than cut.
    function playMove() { sounds.play("move") }
    function playShelf() { sounds.play("shelf") }

    // Your own music, when that's what's on. Fades out rather than cutting when a game opens.
    MediaPlayer {
        id: music
        source: preferences.musicUrl
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            id: speakers
            volume: music.wanted ? 0.42 : 0
            Behavior on volume { NumberAnimation { duration: 450 } }
        }
        readonly property bool wanted: win.roomSound === "music" && !launcher.running && !win.launching
        onWantedChanged: {
            if (wanted) {
                musicPause.stop()
                play()
            } else {
                musicPause.restart()
            }
        }
        Component.onCompleted: if (wanted) play()
    }
    Timer { id: musicPause; interval: 500; onTriggered: music.pause() }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    RoomLight { id: roomLight; lampOn: win.lampOn; still: win.still; awake: win.settled && room.ready; low: win.loading && ritual.phase !== "wrap" }

    Item {
        anchors.fill: parent
        opacity: win.settled && room.ready ? 1 : 0
        Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        // Everything that's in the room, which goes out of focus behind a box held up close.
        Item {
        id: scene
        anchors.fill: parent
        layer.enabled: win.close > 0
        layer.effect: MultiEffect { blurEnabled: true; blurMax: 28; blur: win.close; brightness: -0.10 * win.close; autoPaddingEnabled: false }

        Room {
            id: room
            anchors.fill: parent
            light: roomLight
            unit: win.u
            slide: win.slide
            turn: win.turn
            soft: ritual.near * 0.8
        }

        // The drawer itself, which fades as a game opens.
        Item {
            id: drawer
            anchors.fill: parent

            // The search's words. The field itself isn't seen: it holds the keyboard, and the
            // card over the shelf shows what it holds.
            TextInput {
                id: field
                width: 1
                height: 1
                opacity: 0
                enabled: win.searching
                focus: win.searching
                onTextChanged: if (win.searching) library.search = text
                onTextEdited: if (win.searchZone !== "games") win.searchZone = "games"
                onActiveFocusChanged: if (win.searching && !activeFocus) forceActiveFocus()
                Keys.onPressed: event => {
                    const keys = {}
                    keys[Qt.Key_Left] = "left"
                    keys[Qt.Key_Right] = "right"
                    keys[Qt.Key_Up] = "shelfUp"
                    keys[Qt.Key_Down] = "shelfDown"
                    keys[Qt.Key_Return] = "play"
                    keys[Qt.Key_Enter] = "play"
                    keys[Qt.Key_Escape] = "back"
                    keys[Qt.Key_Tab] = "familyNext"
                    keys[Qt.Key_Backtab] = "familyPrevious"
                    keys[Qt.Key_F1] = "help"
                    // Held down, confirm is one press.
                    if (event.isAutoRepeat && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                        event.accepted = true
                        return
                    }
                    const name = event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier) ? "back" : keys[event.key]
                    if (name) {
                        win.act(name)
                        event.accepted = true
                    }
                }
            }
            readonly property var shelfIds: library.shelves.map(s => s.id)
            readonly property int shelfAt: shelfIds.indexOf(library.shelf)
            function shelfBeside(step) {
                const count = shelfIds.length
                return shelfAt < 0 || count < 2 ? "" : shelfIds[(shelfAt + step + count) % count]
            }

            // The wheel goes up and down the bookcase, a notch at a time.
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                orientation: Qt.Vertical
                property real gathered: 0
                onWheel: event => {
                    // One shelf at a time: what arrives mid-slide is dropped, not saved up.
                    if (win.shelfLeaving || win.searching || win.loading || win.inHand || shelfChange.running) {
                        gathered = 0
                        return
                    }
                    gathered += event.angleDelta.y
                    if (Math.abs(gathered) >= 120) {
                        win.act(gathered > 0 ? "shelfUp" : "shelfDown")
                        gathered = 0
                    }
                }
            }

            // The shelf you're on, which slides when you change shelf.
            Item {
                id: stage
                anchors.fill: parent
                transform: Translate { y: win.slide * win.shelfTravel }

            // The shelves above and below. What you see of them is the drawer over this shelf
            // and the tops of the boxes under it, but they're all there.
            Neighbour {
                id: above
                readonly property string id_: drawer.shelfBeside(-1)
                // Not while the shelf you've left is going by there.
                readonly property bool hidden: win.travelling && win.ghostAt < 0
                visible: !win.searching && !hidden
                width: parent.width
                y: 200 * win.u - win.shelfTravel
                shelfId: id_
                path: win.selections[id_] || ""
                unit: win.u
                light: roomLight
            }
            Neighbour {
                id: below
                readonly property string id_: drawer.shelfBeside(1)
                visible: !win.searching && !(win.travelling && win.ghostAt > 0)
                width: parent.width
                y: 200 * win.u + win.shelfTravel
                shelfId: id_
                path: win.selections[id_] || ""
                unit: win.u
                light: roomLight
            }

            // The shelf. Games stand on the line below them.
            ListView {
                id: shelf
                readonly property real cell: 358 * win.u
                // Where the game you're on stands: in the lamp's light, whatever the screen's width.
                readonly property real spot: 869 * win.u
                y: 200 * win.u
                width: parent.width
                height: 474 * win.u
                orientation: ListView.Horizontal
                model: library
                visible: library.count > 0
                clip: false
                cacheBuffer: cell * 3
                reuseItems: true
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: spot - cell / 2
                preferredHighlightEnd: spot + cell / 2
                highlightMoveDuration: win.still || win.wrapJumping ? 0 : 340
                transform: Translate { id: shelfDrift }
                highlightFollowsCurrentItem: true
                interactive: !win.loading && !win.inHand
                boundsBehavior: Flickable.StopAtBounds
                onMovementEnded: win.selectedPath = library.gameAt(currentIndex).path

                // What else is kept here, before the games and after them.
                header: Item {
                    // Behind the games, which come to stand where it was.
                    z: 0.4
                    width: 420 * win.u
                    height: shelf.height
                    Trinkets {
                        visible: !win.searching
                        end: "left"
                        shelfId: library.shelf
                        cat: win.catShelf === library.shelf
                        unit: win.u
                        light: roomLight
                        from: (parent.x - shelf.contentX) / win.u
                        // 270 is where this starts when you're on the first game.
                        gone: Math.max(0, (270 - from) / 358)
                        opacity: 1 - Math.min(1, ritual.show * 2)
                    }
                }
                footer: Item {
                    width: 900 * win.u
                    height: shelf.height
                    Trinkets {
                        visible: !win.searching
                        shelfId: library.shelf
                        cat: win.catShelf === library.shelf
                        unit: win.u
                        still: win.still
                        asleep: launcher.running
                        light: roomLight
                        playing: win.roomSound !== "quiet"
                        from: (parent.x - shelf.contentX) / win.u
                        // Room for the console.
                        x: ritual.show * Math.max(0, ritual.consoleRight + 24 * win.u - 1048 * win.u)
                    }
                }

                delegate: GameCard {
                    width: shelf.cell
                    height: shelf.height
                    light: roomLight
                    place: (x - shelf.contentX + width / 2) / win.u
                    unit: win.u
                    reducedMotion: win.still
                    readonly property bool chosen: index === shelf.currentIndex
                    // Put by to be used again. It would still show in the picture of the shelf.
                    property bool putBy: false
                    visible: !putBy
                    ListView.onPooled: putBy = true
                    ListView.onReused: putBy = false
                    receded: win.loading && !chosen
                    recededTo: 0
                    show: chosen ? ritual.show : 0
                    hop: chosen ? ritual.hop : 0
                    shift: ritual.shownShift
                    shownScale: ritual.shownScale
                    unwrapped: chosen && ritual.opened
                    flip: chosen ? win.turned : 0
                    onActivated: { win.act("play"); win.confirmDown = false }
                    onHeldDown: win.act("play")
                    onTurnedOver: win.act("pickUp")
                    onPicked: {
                        if (win.loading || win.launching)
                            return
                        if (win.inHand) {
                            win.putDown()
                            return
                        }
                        shelf.currentIndex = index
                        win.selectedPath = path
                    }
                }
            }

            // What's on the shelves above and below, in memory by the time you go there.
            Repeater {
                model: win.searching ? [] : [above.id_, below.id_].filter(id => id !== "").reduce((all, id) => all.concat(Things.before(id), Things.after(id)), [])
                delegate: Image { required property var modelData; visible: false; asynchronous: true; source: "qrc:/room/thing-" + modelData[0] + ".webp" }
            }

            // Nothing to play yet, but someone lives here.
            Trinkets {
                visible: library.total === 0
                y: 200 * win.u
                unit: win.u
                still: win.still
                light: roomLight
                from: 1048
                x: 1048 * win.u
                playing: win.roomSound !== "quiet"
                things: library.total > 0 ? [] : [["books", -598], ["radio", -236], ["plant"], ["blanket"], ["cat"]]
            }

            ShelfLights {
                visible: season.day === "lights" && !win.searching
                y: 712 * win.u
                x: 258 * win.u
                width: parent.width - x
                height: 34 * win.u
                opacity: win.loading ? 0.3 : 0.9
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 320 } }
                unit: win.u
                still: win.still
                paused: launcher.running || win.loading
            }

            // What you're on, written on the cards of the drawer under it.
            component ShelfCard: Card {
                x: 872 * win.u - width / 2
                width: 407 * win.u
                height: 88 * win.u
                unit: win.u
                light: roomLight
            }
            component NameCard: Card {
                x: 1361.7 * win.u - width / 2
                width: 163 * win.u
                height: 60 * win.u
                size: 39
                underSize: 27
                unit: win.u
                light: roomLight
            }
            ShelfCard {
                visible: library.count > 0 && !win.searching
                y: 792.5 * win.u - height / 2
                text: win.current ? win.current.title : ""
                under: !win.current ? ""
                       : ritual.phase === "wrap" ? ritual.wrapHint
                       : ritual.phase === "hold" ? (ritual.cartridge ? qsTr("Dusty contacts?") : qsTr("Any scratches?")) + "  " + qsTr("Let go to play")
                       : (win.current.discs > 1 ? [qsTr("%n discs", "", win.current.discs)] : []).concat(ritual.busy && ritual.opened ? [] :
                          [win.current.sealed ? qsTr("Still sealed") : win.playedText(win.current.lastPlayed, false)]).join("  ·  ")
            }
            NameCard {
                visible: library.count > 0 || win.searching || library.total === 0
                y: 792.5 * win.u - height / 2
                text: win.searching ? (win.searchZone === "games" && win.current ? win.current.systemLabel : qsTr("Search")) : library.total === 0 ? "Nook" : library.shelfLabel
                under: qsTr("%n games", "", library.count)
            }
            ShelfCard {
                visible: library.total === 0
                y: 792.5 * win.u - height / 2
                text: qsTr("The drawer is empty")
                under: qsTr("Put your games in %1").arg(library.romsPath)
            }
            // The drawer over your head belongs to the shelf above.
            ShelfCard {
                visible: !win.searching && !!above.game && !above.hidden
                y: 43.7 * win.u - height / 2
                text: above.game ? above.game.title : ""
                under: !above.game ? "" : above.game.sealed ? qsTr("Still sealed") : win.playedText(above.game.lastPlayed, false)
            }
            NameCard {
                visible: !win.searching && !!above.game && !above.hidden
                y: 43.7 * win.u - height / 2
                text: above.game ? (library.shelves.find(s => s.id === above.id_) || { label: "" }).label : ""
                under: qsTr("%n games", "", above.count)
            }
            }

            // The shelf you've just left, going the other way.
            ShaderEffectSource {
                id: ghost
                property real from: 0
                property real to: stage.height
                sourceRect: Qt.rect(0, from, stage.width, to - from)
                width: stage.width
                height: to - from
                live: false
                // Taken out of sight, before anything moves.
                y: win.shelfLeaving && ghostWait.running ? stage.height * 4 : from + (win.slide + win.ghostAt) * win.shelfTravel
                visible: sourceItem !== null
                onScheduledUpdateCompleted: win.swapShelf()
            }

            // The clock's hands go with its face, which only the drawer under this shelf has.
            WallClock {
                x: 1524 * win.u - width / 2
                y: (791.5 + win.slide * 748.8) * win.u - height / 2
                opacity: win.slide < 0 ? 1 + win.slide : 1
                unit: win.u
                light: roomLight
            }
            WallClock {
                visible: win.slide !== 0 && ghost.visible
                x: 1524 * win.u - width / 2
                y: (791.5 + (win.slide + win.ghostAt) * 748.8) * win.u - height / 2
                opacity: win.slide > 0 ? win.slide : 1
                unit: win.u
                light: roomLight
            }

            // What you're looking for goes on the card over the shelf, and the drawer under it
            // is a tray of letters.
            Card {
                visible: win.searching
                x: 872 * win.u - width / 2
                y: 43.7 * win.u - height / 2
                width: 407 * win.u
                height: 88 * win.u
                unit: win.u
                light: roomLight
                text: field.text
                caret: blink.on
                under: field.text.trim() === "" ? (win.searchKeys ? qsTr("Pick letters to search every shelf") : qsTr("Type to search every shelf"))
                       : library.count > 0 ? qsTr("Looking for")
                       : library.searchConsoles.length > 0 ? qsTr("No games match") : qsTr("Nothing matches")
                Timer { id: blink; property bool on: true; interval: 520; repeat: true; running: win.searching && !win.still; onTriggered: on = !on; onRunningChanged: on = true }
            }
            SearchBar {
                id: letters
                visible: opacity > 0
                opacity: win.searching ? 1 : 0
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 160 } }
                enabled: win.searching
                unit: win.u
                light: roomLight
                at: win.keyIndex
                active: win.searchKeys && win.searchZone === "keys"
                onTyped: key => win.typeKey(key)
            }
            // The consoles that match, on tags along the board.
            Row {
                visible: win.searching && library.searchConsoles.length > 0
                x: 872 * win.u - width / 2
                y: 872 * win.u
                spacing: 16 * win.u
                Repeater {
                    model: win.searching ? library.searchConsoles : []
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool on: win.searchZone === "consoles" && index === win.consoleIndex
                        readonly property real lit: roomLight.tag * (on || chipHover.containsMouse ? 1 : 0.82)
                        width: chip.width + 34 * win.u
                        height: 58 * win.u
                        radius: 2 * win.u
                        antialiasing: true
                        rotation: index % 2 ? 0.7 : -0.8
                        y: on ? -6 * win.u : 0
                        color: Qt.rgba(0.90 * lit, 0.79 * lit, 0.59 * lit, 1)
                        border.color: on ? "#9c2f22" : Qt.rgba(0.70 * lit, 0.58 * lit, 0.40 * lit, 1)
                        border.width: Math.max(1, (on ? 2.5 : 1) * win.u)
                        Row {
                            id: chip
                            anchors.centerIn: parent
                            spacing: 12 * win.u
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 38 * win.u
                                width: implicitHeight > 0 ? height * implicitWidth / implicitHeight : height
                                source: library.consoleArt(modelData.id)
                                sourceSize.height: Math.ceil(76 * win.u)
                                smooth: true
                                mipmap: true
                            }
                            Ink {
                                anchors.verticalCenter: parent.verticalCenter
                                unit: win.u
                                size: 27
                                text: modelData.label + "  ·  " + qsTr("%n games", "", modelData.count)
                            }
                        }
                        MouseArea {
                            id: chipHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.leaveSearchFor(modelData.id, "")
                        }
                    }
                }
            }

            // The bookcase's upright, and the lamp, which stays where it is. The games pass behind the lamp.
            Room {
                anchors.fill: parent
                front: true
                light: roomLight
                unit: win.u
                soft: ritual.near * 0.8
                slide: win.slide
                turn: win.turn
            }
            // The shade or the chain: either switches it.
            component Switch: MouseArea { cursorShape: Qt.PointingHandCursor; onClicked: win.switchLamp() }
            Switch { x: 262 * win.u; y: 0; width: 300 * win.u; height: 190 * win.u; enabled: !win.loading && !win.inHand }
            Switch { x: 420 * win.u; y: 190 * win.u; width: 34 * win.u; height: 190 * win.u; enabled: !win.loading && !win.inHand }

            // After the shelf, which would otherwise take its clicks.
            Cubbies {
                id: cubbies
                away: ritual.out > 0 ? 1 : 0
                light: roomLight
                unit: win.u
                turn: win.turn
                reducedMotion: win.still
                enabled: !win.searching && !win.loading
                layer.enabled: ritual.near > 0
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: ritual.near * 0.8; autoPaddingEnabled: false }
                onChosen: id => {
                    if (library.total > 0) win.goToShelfId(id)
                    else win.say(qsTr("Put %1 games in %2").arg(library.lineup("").find(c => c.id === id).label).arg(library.romsPath + "/" + id))
                }
            }

            // A word for the day.
            PaperTag {
                visible: season.greeting !== ""
                x: 1361.7 * win.u - width / 2
                y: 106 * win.u
                unit: win.u
                size: 30
                rotation: -1.6
                lit: roomLight.tag
                text: season.greeting
                opacity: win.loading ? 0 : 1
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 300 } }
            }
        }
        }

        // Paper tags, for what the buttons do.
        component HelpTag: PadHint {
            position: "start"
            // A question mark is something to look for, while you're searching.
            keyLabel: win.searching ? "F1" : "?"
            unit: win.u
            lit: roomLight.tag
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.act("help") }
        }
        Item {
            anchors.fill: parent
            // By itself when the rest are put away.
            HelpTag {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20 * win.u
                label: qsTr("Buttons")
                visible: opacity > 0
                opacity: hintRow.free && !hintRow.wanted ? 1 : 0
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 220 } }
            }
            Row {
                id: hintRow
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20 * win.u
                spacing: 13 * win.u
                visible: opacity > 0
                readonly property bool free: !win.loading && !win.launching && win.overlay === ""
                readonly property bool wanted: free && (win.hinting || win.hintsHeld)
                opacity: wanted ? 1 : 0
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 220 } }

                PadHint {
                    visible: win.searching ? win.searchZone !== "games" || library.count > 0 : library.count > 0
                    position: win.confirmButton
                    keyLabel: "Enter"
                    label: win.inHand && win.handGame.discs > 1 ? qsTr("Play disc %1").arg(win.pickedDisc + 1)
                           : win.searching && win.searchZone === "keys" ? qsTr("Type")
                           : win.searching && win.searchZone === "consoles" ? qsTr("Open shelf") : qsTr("Play")
                    unit: win.u; lit: roomLight.tag
                }
                PadHint {
                    visible: win.searching && win.searchZone === "keys"
                    position: "west"
                    keyLabel: "⌫"
                    label: qsTr("Delete")
                    unit: win.u; lit: roomLight.tag
                }
                PadHint {
                    visible: win.searching && !win.inHand && win.searchZone === "games" && library.count > 0
                    position: "shoulder"
                    keyLabel: "Tab"
                    label: qsTr("Go to its shelf")
                    unit: win.u; lit: roomLight.tag
                }
                PadHint {
                    visible: !win.inHand && !!win.current && (!win.searching || win.searchZone === "games")
                    position: "west"
                    keyLabel: "D"
                    label: win.current && win.current.discs > 1 ? qsTr("Discs") : qsTr("Turn over")
                    unit: win.u; lit: roomLight.tag
                }
                PadHint {
                    visible: win.inHand
                    position: "north"
                    keyLabel: win.searching ? "" : "F"
                    label: win.handGame.favourite ? qsTr("Unfavourite") : qsTr("Favourite")
                    unit: win.u; lit: roomLight.tag
                }
                PadHint { visible: !win.inHand && !win.searching && library.shelves.length > 1; position: "dpad"; keyLabel: "↑ ↓"; label: qsTr("Console"); unit: win.u; lit: roomLight.tag }
                PadHint { visible: !win.inHand && !win.searching; position: "select"; keyLabel: "/"; label: qsTr("Search"); unit: win.u; lit: roomLight.tag }
                PadHint { visible: !win.inHand && !win.searching; position: "north"; keyLabel: "M"; label: qsTr("Rain, music"); unit: win.u; lit: roomLight.tag }
                PadHint {
                    position: win.backButton
                    keyLabel: "Esc"
                    label: win.inHand ? qsTr("Put back") : win.searching ? qsTr("Close search") : qsTr("Close")
                    unit: win.u; lit: roomLight.tag
                }
                HelpTag { label: qsTr("More") }
            }

            PaperTag {
                x: Math.max(20 * win.u, 872 * win.u - width / 2)
                y: 868 * win.u - height / 2
                widest: win.width - 40 * win.u
                unit: win.u
                size: 31
                rotation: -0.8
                lit: roomLight.tag
                text: win.toast !== "" ? win.toast : last
                property string last: ""
                onTextChanged: if (win.toast !== "") last = win.toast
                visible: opacity > 0
                opacity: win.toast !== "" ? 1 : 0
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 200 } }
            }
        }

        // A click anywhere else puts the box back.
        MouseArea {
            anchors.fill: parent
            enabled: win.inHand
            onClicked: win.putDown()
        }

        CatalogCard {
            // From where the box stood to where it's held.
            x: (869 + (card_.box[0] + card_.box[2] / 2 - 869) * shown) * win.u - width / 2
            y: card_.box[1] * win.u
            light: roomLight
            readonly property var card_: ({ box: Things.boxes.back })
            opacity: drawer.opacity * (ritual.busy ? 0 : 1)
            unit: win.u
            reducedMotion: win.still
            turned: win.turned
            game: win.handGame
            lastPlayed: win.agoText(win.handGame.lastPlayed, !!win.handGame.sealed)
            pickedDisc: win.pickedDisc
            onDiscPicked: disc => {
                if (disc === win.pickedDisc) {
                    win.act("play")
                    win.confirmDown = false
                } else {
                    win.pickedDisc = disc
                    win.playMove()
                }
            }
        }

        LoadRitual {
            id: ritual
            anchors.fill: parent
            unit: win.u
            card: shelf.currentItem
            floorY: 674 * unit
            // Where the box is on the shelf, and where its console's kept.
            spot: 869 * unit
            cubby: Qt.point(122.4 * unit, 549 * unit)
            light: roomLight
            held: win.confirmDown
            onLeaving: win.launching = true
            onLaunch: win.startGame()
        }

        NoteOverlay {
            id: helpNote
            anchors.fill: parent
            unit: win.u
            light: roomLight
            reducedMotion: win.still
            shown: win.overlay === "help"

            Column {
                width: helpNote.wide
                Ink {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Finding your way around")
                    unit: win.u
                    size: 50
                    light: roomLight
                    fontSizeMode: Text.HorizontalFit
                    bottomPadding: 6 * win.u
                }
                Repeater {
                    // The buttons on whichever you're using.
                    model: [
                        [qsTr("Choose a game"), qsTr("D-pad or stick"), "← →"],
                        [qsTr("Another console"), qsTr("Up or down"), "↑ ↓"],
                        [qsTr("Jump to the next family"), qsTr("Shoulders"), "Tab"],
                        [qsTr("Play it"), gamepad.nintendoLayout ? qsTr("A button") : qsTr("Bottom button"), "Enter"],
                        [qsTr("Hold it a moment first"), qsTr("Keep holding"), qsTr("hold Enter")],
                        [qsTr("Turn the box over"), qsTr("Left button"), "D"],
                        [qsTr("Favourite, from the back"), qsTr("Top button"), "F"],
                        [qsTr("Search"), qsTr("Select"), "/"],
                        [qsTr("The lamp"), qsTr("Press the right stick"), "N"],
                        [qsTr("Rain or music"), qsTr("Top button"), "M"],
                        [qsTr("Leave a game"), qsTr("Hold Select + Start"), qsTr("hold Select + Start")],
                        [qsTr("Game menu, in RetroArch"), qsTr("Home button"), qsTr("Home button")],
                        [qsTr("Close the drawer"), gamepad.nintendoLayout ? qsTr("B button") : qsTr("Right button"), "Q"]
                    ]
                    delegate: Item {
                        required property var modelData
                        width: helpNote.wide
                        height: 34 * win.u
                        Ink { id: what; text: modelData[0]; unit: win.u; size: 32; light: roomLight }
                        Ink {
                            anchors.right: parent.right
                            width: Math.min(implicitWidth, parent.width - what.width - 12 * win.u)
                            text: gamepad.inUse ? modelData[1] : modelData[2]
                            unit: win.u
                            size: 32
                            fontSizeMode: Text.HorizontalFit
                            pen: "brown"
                            light: roomLight
                        }
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 20 * win.u
            spacing: 13 * win.u
            visible: opacity > 0
            opacity: win.overlay === "help" ? 1 : 0
            Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 160 } }
            PadHint { position: win.backButton; keyLabel: "Esc"; label: qsTr("Back"); unit: win.u; lit: roomLight.tag }
            HelpTag { visible: !win.hintsHeld; label: qsTr("Put the tags away") }
        }

        NoteOverlay {
            id: quitNote
            anchors.fill: parent
            unit: win.u
            size: 0.6
            light: roomLight
            reducedMotion: win.still
            shown: win.overlay === "quit"

            Column {
                width: quitNote.wide
                spacing: 34 * win.u
                Ink {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: qsTr("Close the drawer?")
                    unit: win.u
                    size: 40
                    lineHeight: 0.85
                    light: roomLight
                }
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14 * win.u
                    PadHint { anchors.horizontalCenter: parent.horizontalCenter; position: win.confirmButton; keyLabel: "Enter"; label: qsTr("Close"); unit: win.u; lit: roomLight.tag }
                    PadHint { anchors.horizontalCenter: parent.horizontalCenter; position: win.backButton; keyLabel: "Esc"; label: qsTr("Stay"); unit: win.u; lit: roomLight.tag }
                }
            }
        }

        NoteOverlay {
            id: errorNote
            anchors.fill: parent
            unit: win.u
            light: roomLight
            reducedMotion: win.still
            shown: win.overlay === "error"

            Column {
                width: errorNote.wide
                spacing: 20 * win.u
                Ink {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("That game didn't start")
                    unit: win.u
                    size: 50
                    fontSizeMode: Text.HorizontalFit
                    light: roomLight
                }
                // It may name a file or a package, so it's as large as fits and all of it's there.
                Ink {
                    width: parent.width
                    height: 330 * win.u
                    text: launcher.lastError
                    wrapMode: Text.Wrap
                    fontSizeMode: Text.Fit
                    minimumPixelSize: Math.round(18 * win.u)
                    unit: win.u
                    size: 36
                    light: roomLight
                }
                PadHint { anchors.horizontalCenter: parent.horizontalCenter; position: win.confirmButton; keyLabel: "Enter"; label: qsTr("Okay"); unit: win.u; lit: roomLight.tag }
            }
        }

        // Lights out, as the game comes up. And on again after.
        Rectangle {
            anchors.fill: parent
            color: "black"
            visible: opacity > 0
            opacity: win.launching ? 1 : 0
            Behavior on opacity { enabled: !win.still; NumberAnimation { duration: win.launching ? 420 : 700; easing.type: Easing.InOutQuad } }
        }
    }
}
