import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Effects
import QtMultimedia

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

    function toggleMusic() {
        if (preferences.musicUrl.toString() === "") {
            say(qsTr("Add a music file to %1 to hear it here").arg(preferences.musicFolder))
            return
        }
        preferences.musicEnabled = !preferences.musicEnabled
        say(preferences.musicEnabled ? qsTr("Music on") : qsTr("Music off"))
    }

    // Up or down the bookcase: the shelf slides away the way you're going and
    // the next one comes in from the other side. At the top or the bottom it
    // only nudges, so you can feel there's nowhere further.
    property string shelfTarget: ""
    property int shelfDirection: 1
    property bool shelfLeaving: false
    // How far the page moves: about the way from the shelf to the one peeking in.
    readonly property real shelfTravel: 150 * u

    function goToShelf(target, direction) {
        if (target === "" || target === library.shelf) {
            // Holding the stick shouldn't rattle against the end.
            if (nudge.running)
                return
            gamepad.rumble(0.45, 0, 45)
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
        shelfChange.restart()
    }

    function goToShelfId(id) {
        const order = library.shelves.map(s => s.id)
        goToShelf(id, order.indexOf(id) > order.indexOf(library.shelf) ? 1 : -1)
    }

    SequentialAnimation {
        id: shelfChange
        PropertyAction { target: win; property: "shelfLeaving"; value: true }
        ParallelAnimation {
            NumberAnimation { target: stage; property: "opacity"; to: 0; duration: 200; easing.type: Easing.InCubic }
            NumberAnimation { target: stageMove; property: "y"; to: -win.shelfDirection * win.shelfTravel; duration: 200; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                win.inHand = false
                library.shelf = win.shelfTarget
                win.restoreSelection()
                stageMove.y = win.shelfDirection * win.shelfTravel
                win.shelfLeaving = false
                Qt.callLater(win.runWaiting)
            }
        }
        ParallelAnimation {
            NumberAnimation { target: stage; property: "opacity"; to: 1; duration: 320; easing.type: Easing.OutCubic }
            NumberAnimation { target: stageMove; property: "y"; to: 0; duration: 320; easing.type: Easing.OutCubic }
        }
    }

    SequentialAnimation {
        id: nudge
        NumberAnimation { target: stageMove; property: "y"; to: -win.shelfDirection * 10 * win.u; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: stageMove; property: "y"; to: 0; duration: 220; easing.type: Easing.OutBack }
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
        case "music": toggleMusic(); return
        case "help": overlay = "help"; return
        }
        if (searchZone === "keys") {
            const keys = letters.all.length
            switch (name) {
            case "left": keyIndex = (keyIndex - 1 + keys) % keys; playMove(); break
            case "right": keyIndex = (keyIndex + 1) % keys; playMove(); break
            case "play": typeKey(letters.all[keyIndex]); break
            case "pickUp": typeKey("delete"); break
            case "shelfDown":
                if (library.count > 0) searchZone = "games"
                else if (hits > 0) searchZone = "consoles"
                else break
                playShelf()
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
                if (library.count > 0) searchZone = "games"
                else if (searchKeys) searchZone = "keys"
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
        case "shelfUp": if (searchKeys) { searchZone = "keys"; playShelf() } break
        case "shelfDown": if (hits > 0) { searchZone = "consoles"; playShelf() } break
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
        if (overlay !== "") {
            if (name === "play" || name === "back" || name === "help") {
                overlay = ""
                launcher.clearError()
            }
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
        case "music": toggleMusic(); break
        case "help": overlay = "help"; break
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

    Component.onCompleted: Qt.callLater(restoreSelection)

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
    Shortcut { sequence: "M"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("music") }
    Shortcut { sequences: ["?", "Shift+/", "F1"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("help") }
    Shortcut { sequences: ["/", "Ctrl+F"]; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: win.act("search") }
    Shortcut { sequence: "Q"; enabled: !win.searching; context: Qt.ApplicationShortcut; onActivated: Qt.quit() }

    // A soft ring between games, and a deeper one between shelves. They ring
    // for longer than it takes to scroll, so they overlap rather than cut.
    function playMove() { sounds.play("move") }
    function playShelf() { sounds.play("shelf") }

    // Off by default. Fades out rather than cutting when a game opens.
    MediaPlayer {
        id: music
        source: preferences.musicUrl
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {
            id: speakers
            volume: music.wanted ? 0.42 : 0
            Behavior on volume { NumberAnimation { duration: 450 } }
        }
        readonly property bool wanted: preferences.musicEnabled && !launcher.running && !win.launching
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
    Item {
        anchors.fill: parent
        opacity: win.settled ? 1 : 0
        Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 260; easing.type: Easing.OutQuad } }
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        Backdrop {
            anchors.fill: parent
            art: win.current ? win.current.art : ""
            hue: win.current ? win.current.hue : 220
            hasGame: library.count > 0
            reducedMotion: win.still
            paused: launcher.running
            unit: win.u
        }

        Fireworks {
            anchors.fill: parent
            visible: season.day === "fireworks" && !win.still
            opacity: drawer.opacity * 0.8
            paused: launcher.running
            unit: win.u
        }

        // The drawer itself, which fades as a game opens.
        Item {
            id: drawer
            anchors.fill: parent
            opacity: win.launching ? 0 : 1
            Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 420; easing.type: Easing.InOutQuad } }

            // Everything but the box steps back while a game loads, or while one
            // is in your hand.
            property real hush: win.loading ? 0.1 : win.inHand ? 0.35 : 1
            Behavior on hush { enabled: !win.still; NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            Text {
                id: wordmark
                x: 64 * win.u
                y: 42 * win.u
                text: "nook"
                color: theme.foreground
                opacity: drawer.hush
                font.family: win.serif
                font.italic: true
                font.pixelSize: Math.round(34 * win.u)
            }

            // Which shelf you're on, and how many games stand on it.
            Text {
                id: shelfName
                visible: library.count > 0 && !win.searching
                x: Math.max(drawer.contentX, wordmark.x + wordmark.width + 24 * win.u)
                anchors.baseline: wordmark.baseline
                opacity: stage.opacity * drawer.hush
                text: library.shelfLabel
                color: theme.foreground
                font.pixelSize: Math.round(22 * win.u)
            }
            Text {
                visible: shelfName.visible
                anchors.left: shelfName.right
                anchors.leftMargin: 12 * win.u
                anchors.baseline: wordmark.baseline
                opacity: stage.opacity * 0.45 * drawer.hush
                text: library.count
                color: theme.foreground
                font.family: win.mono
                font.pixelSize: Math.round(15 * win.u)
            }

            // The search, where the shelf's name was. The field itself isn't
            // seen: it holds the keyboard, and this shows what it holds.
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
            Text {
                id: searchLabel
                visible: win.searching
                x: Math.max(drawer.contentX, wordmark.x + wordmark.width + 24 * win.u)
                anchors.baseline: wordmark.baseline
                text: qsTr("Search")
                color: theme.foreground
                opacity: 0.5
                font.pixelSize: Math.round(22 * win.u)
            }
            Text {
                id: typed
                visible: win.searching
                anchors.left: searchLabel.right
                anchors.leftMargin: 14 * win.u
                anchors.baseline: wordmark.baseline
                text: field.text
                color: theme.foreground
                font.pixelSize: Math.round(22 * win.u)
            }
            Rectangle {
                visible: win.searching
                anchors.left: typed.right
                anchors.leftMargin: (field.text === "" ? 0 : 3) * win.u
                anchors.verticalCenter: searchLabel.verticalCenter
                width: Math.max(2, 2 * win.u)
                height: searchLabel.height * 0.8
                color: theme.foreground
                SequentialAnimation on opacity {
                    running: win.searching && !win.still
                    loops: Animation.Infinite
                    PauseAnimation { duration: 520 }
                    NumberAnimation { to: 0; duration: 80 }
                    PauseAnimation { duration: 420 }
                    NumberAnimation { to: 1; duration: 80 }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 64 * win.u
                anchors.verticalCenter: wordmark.verticalCenter
                spacing: 24 * win.u
                opacity: drawer.hush

                Text {
                    visible: season.greeting !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: season.greeting
                    color: theme.foreground
                    opacity: 0.85
                    font.family: win.serif
                    font.italic: true
                    font.pixelSize: Math.round(18 * win.u)
                }

                Text {
                    visible: preferences.musicEnabled
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Music")
                    color: theme.foreground
                    opacity: 0.6
                    font.pixelSize: Math.round(15 * win.u)
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8 * win.u
                    height: width
                    radius: width / 2
                    color: gamepad.connected ? theme.foreground : "transparent"
                    border.color: theme.muted
                    border.width: Math.max(1, win.u)
                    opacity: 0.7
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: gamepad.connected ? gamepad.name : qsTr("No controller")
                    color: theme.foreground
                    opacity: 0.6
                    font.pixelSize: Math.round(15 * win.u)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.now
                    color: theme.foreground
                    opacity: 0.8
                    font.family: win.mono
                    font.pixelSize: Math.round(17 * win.u)
                }
            }

            // The shelves above and below, peeking in.
            readonly property var shelfIds: library.shelves.map(s => s.id)
            readonly property int shelfAt: shelfIds.indexOf(library.shelf)

            // Where everything beside the rail starts.
            readonly property real contentX: 184 * win.u

            // They move with the shelf, so going up or down slides the whole
            // page rather than swapping one row.
            Item {
                anchors.fill: parent
                opacity: stage.opacity * (win.loading || win.inHand ? drawer.hush * 0.5 : 1)
                transform: Translate { y: stageMove.y }

                PeekShelf {
                    x: drawer.contentX
                    y: 104 * win.u
                    width: parent.width - drawer.contentX
                    height: 56 * win.u
                    coverHeight: 44 * win.u
                    unit: win.u
                    reducedMotion: win.still
                    arrow: "↑"
                    shelfId: !win.searching && drawer.shelfAt > 0 ? drawer.shelfIds[drawer.shelfAt - 1] : ""
                    onChosen: id => win.goToShelfId(id)
                }

                PeekShelf {
                    x: drawer.contentX
                    y: shelf.y + shelf.height + 34 * win.u
                    width: parent.width - drawer.contentX
                    height: 84 * win.u
                    coverHeight: 66 * win.u
                    unit: win.u
                    reducedMotion: win.still
                    arrow: "↓"
                    shelfId: !win.searching && drawer.shelfAt >= 0 && drawer.shelfAt < drawer.shelfIds.length - 1 ? drawer.shelfIds[drawer.shelfAt + 1] : ""
                    onChosen: id => win.goToShelfId(id)
                }
            }

            // Searching with a controller: the letters, where the shelf above was.
            SearchBar {
                id: letters
                visible: win.searching && win.searchKeys
                x: drawer.contentX
                y: 108 * win.u
                unit: win.u
                at: win.keyIndex
                active: win.searchZone === "keys"
                onTyped: key => win.typeKey(key)
            }

            // The consoles that match, where the shelf below was.
            Row {
                visible: win.searching && library.searchConsoles.length > 0
                x: drawer.contentX
                y: shelf.y + shelf.height + 40 * win.u
                spacing: 16 * win.u

                Repeater {
                    model: win.searching ? library.searchConsoles : []
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool on: win.searchZone === "consoles" && index === win.consoleIndex
                        width: chip.width + 40 * win.u
                        height: 70 * win.u
                        radius: Math.min(8 * win.u, theme.radius)
                        color: on ? Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.12) : "transparent"
                        border.color: on ? theme.foreground : theme.muted
                        border.width: Math.max(1, (on ? 2 : 1) * win.u)
                        opacity: on || chipHover.containsMouse ? 1 : 0.66

                        Row {
                            id: chip
                            anchors.centerIn: parent
                            spacing: 14 * win.u
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 34 * win.u
                                width: implicitHeight > 0 ? height * implicitWidth / implicitHeight : height
                                source: library.consoleArt(modelData.id)
                                sourceSize.height: Math.ceil(68 * win.u)
                                smooth: true
                                mipmap: true
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Text { text: modelData.label; color: theme.foreground; font.pixelSize: Math.round(17 * win.u) }
                                Text {
                                    text: qsTr("%n games", "", modelData.count)
                                    color: theme.foreground
                                    opacity: 0.66
                                    font.pixelSize: Math.round(13 * win.u)
                                }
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

            // Nothing to show yet, or nothing found.
            Text {
                visible: win.searching && library.count === 0
                x: 64 * win.u
                y: shelf.y + shelf.height * 0.42
                width: parent.width - 128 * win.u
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: field.text.trim() === "" ? (win.searchKeys ? qsTr("Pick letters to search every shelf") : qsTr("Type to search every shelf"))
                      : library.searchConsoles.length > 0 ? qsTr("No games match “%1”").arg(field.text.trim())
                      : qsTr("Nothing matches “%1”").arg(field.text.trim())
                color: theme.foreground
                opacity: 0.6
                font.family: win.serif
                font.pixelSize: Math.round(30 * win.u)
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
                transform: Translate { id: stageMove }

            // The shelf. Games stand on the line below them.
            ListView {
                id: shelf
                readonly property real cell: 400 * win.u
                y: 178 * win.u
                width: parent.width
                height: 510 * win.u
                orientation: ListView.Horizontal
                model: library
                visible: library.count > 0
                clip: false
                cacheBuffer: cell * 3
                reuseItems: true
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - cell) / 2
                preferredHighlightEnd: (width + cell) / 2
                highlightMoveDuration: win.still || win.wrapJumping ? 0 : 340
                transform: Translate { id: shelfDrift }
                highlightFollowsCurrentItem: true
                interactive: !win.loading && !win.inHand
                boundsBehavior: Flickable.StopAtBounds
                onMovementEnded: win.selectedPath = library.gameAt(currentIndex).path

                // The console itself stands at the start of its shelf, like a bookend.
                header: Item {
                    readonly property string system: library.shelf === "recent" || library.shelf === "favourites" || win.searching ? "" : library.shelf
                    width: system === "" ? 0 : Math.max(bookend.width + 90 * win.u, 0)
                    height: shelf.height
                    Rectangle {
                        visible: bookend.visible
                        anchors.horizontalCenter: bookend.horizontalCenter
                        y: parent.height - height / 2
                        width: bookend.width * (parent.system === "" ? 0 : library.look(parent.system).footprint)
                        height: 16 * win.u
                        radius: height / 2
                        color: "black"
                        opacity: (theme.dark ? 0.55 : 0.24) * bookend.opacity
                        layer.enabled: true
                        layer.effect: MultiEffect { blurEnabled: true; blur: 0.7; blurMax: 20 }
                    }
                    Image {
                        id: bookend
                        visible: parent.system !== ""
                        source: library.consoleArt(parent.system)
                        anchors.bottom: parent.bottom
                        x: 40 * win.u
                        width: (parent.system === "" ? 0 : library.look(parent.system).consoleWidth) * 0.78 * win.u
                        height: implicitWidth > 0 ? width * implicitHeight / implicitWidth : 0
                        sourceSize.width: Math.ceil(width * 2)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        opacity: (win.loading ? 0 : win.inHand ? 0.12 : 1) * clear
                        // Gone before it would reach the rail, like the boxes.
                        readonly property real clear: Math.max(0, Math.min(1, (parent.x + x - shelf.contentX - 150 * win.u) / (90 * win.u)))
                        Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 280 } }
                    }
                }

                delegate: GameCard {
                    width: shelf.cell
                    height: shelf.height
                    // Boxes fade out before they'd run under the rail.
                    readonly property real leftEdge: x - shelf.contentX + width / 2 - 150 * win.u
                    opacity: Math.max(0, Math.min(1, (leftEdge - 150 * win.u) / (120 * win.u)))
                    unit: win.u
                    reducedMotion: win.still
                    readonly property bool chosen: index === shelf.currentIndex
                    receded: (win.inHand || win.loading) && !chosen
                    recededTo: win.loading ? 0 : 0.12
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

            Rectangle {
                id: shelfLine
                visible: library.count > 0
                y: shelf.y + shelf.height + 1
                x: drawer.contentX
                // Runs off the far side, as the games do.
                width: parent.width - x
                height: Math.max(1, win.u)
                color: theme.foreground
                opacity: 0.2
            }

            ShelfLights {
                visible: season.day === "lights" && library.count > 0
                anchors.top: shelfLine.bottom
                x: shelfLine.x
                width: shelfLine.width
                height: 34 * win.u
                opacity: win.loading ? 0.3 : 0.9
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 320 } }
                unit: win.u
                still: win.still
                paused: launcher.running || win.loading
            }
            }

            // After the shelf, which would otherwise take its clicks.
            ShelfRail {
                visible: library.total > 0
                x: 57 * win.u
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -8 * win.u
                unit: win.u
                reducedMotion: win.still
                enabled: !win.searching && !win.loading
                opacity: win.searching ? 0 : win.loading ? 0.1 : win.inHand ? 0.35 : 1
                Behavior on opacity { enabled: !win.still; NumberAnimation { duration: 200 } }
                onChosen: id => win.goToShelfId(id)
            }

            // What you're on.
            Column {
                visible: library.count > 0
                opacity: stage.opacity * (win.inHand ? 0 : 1)
                Behavior on opacity { enabled: !win.still && !shelfChange.running; NumberAnimation { duration: 200 } }
                x: drawer.contentX
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 56 * win.u
                width: parent.width - x - 64 * win.u
                spacing: 8 * win.u

                Text {
                    width: parent.width
                    text: win.current ? win.current.title : ""
                    color: theme.foreground
                    elide: Text.ElideRight
                    font.family: win.serif
                    font.pixelSize: Math.round(50 * win.u)
                }
                Text {
                    text: !win.current ? ""
                          : ritual.phase === "wrap" ? ritual.wrapHint
                          : ritual.phase === "hold" ? (ritual.cartridge ? qsTr("Dusty contacts?") : qsTr("Any scratches?")) + "  " + qsTr("Let go to play")
                          : [win.current.systemLabel].concat(win.current.discs > 1 ? [qsTr("%n discs", "", win.current.discs)] : [],
                                                             ritual.busy && ritual.opened ? [] :
                                                             [win.current.sealed ? qsTr("Still sealed") : win.playedText(win.current.lastPlayed, false)]).join("  ·  ")
                    color: theme.foreground
                    opacity: 0.62
                    font.pixelSize: Math.round(18 * win.u)
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 64 * win.u
                anchors.bottom: parent.bottom
                // Level with the line under the title, so a long title passes above.
                anchors.bottomMargin: 50 * win.u
                spacing: 30 * win.u
                visible: !win.loading && !win.launching

                PadHint {
                    visible: win.searching ? win.searchZone !== "games" || library.count > 0 : library.count > 0
                    position: win.confirmButton
                    keyLabel: "Enter"
                    label: win.inHand && win.handGame.discs > 1 ? qsTr("Play disc %1").arg(win.pickedDisc + 1)
                           : win.searching && win.searchZone === "keys" ? qsTr("Type")
                           : win.searching && win.searchZone === "consoles" ? qsTr("Open shelf") : qsTr("Play")
                    unit: win.u
                }
                PadHint {
                    visible: win.searching && win.searchZone === "keys"
                    position: "west"
                    keyLabel: "⌫"
                    label: qsTr("Delete")
                    unit: win.u
                }
                PadHint {
                    visible: win.searching && !win.inHand && win.searchZone === "games" && library.count > 0
                    position: "shoulder"
                    keyLabel: "Tab"
                    label: qsTr("Go to its shelf")
                    unit: win.u
                }
                PadHint {
                    visible: !win.inHand && !!win.current && (!win.searching || win.searchZone === "games")
                    position: "west"
                    keyLabel: "D"
                    label: win.current && win.current.discs > 1 ? qsTr("Discs") : qsTr("Turn over")
                    unit: win.u
                }
                PadHint {
                    visible: win.inHand
                    position: "north"
                    keyLabel: win.searching ? "" : "F"
                    label: win.handGame.favourite ? qsTr("Unfavourite") : qsTr("Favourite")
                    unit: win.u
                }
                PadHint { visible: !win.inHand && !win.searching && library.shelves.length > 1; position: "dpad"; keyLabel: "↑ ↓"; label: qsTr("Console"); unit: win.u }
                PadHint { visible: !win.inHand && !win.searching; position: "select"; keyLabel: "/"; label: qsTr("Search"); unit: win.u }
                PadHint { visible: !win.inHand && !win.searching; position: "north"; keyLabel: "M"; label: qsTr("Music"); unit: win.u }
                PadHint {
                    position: win.backButton
                    keyLabel: "Esc"
                    label: win.inHand ? qsTr("Put back") : win.searching ? qsTr("Close search") : qsTr("Close")
                    unit: win.u
                }
            }

            // No games at all yet.
            Column {
                visible: library.total === 0
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -24 * win.u
                spacing: 18 * win.u
                width: Math.min(parent.width * 0.86, 1260 * win.u)

                ConsoleShelf {
                    anchors.horizontalCenter: parent.horizontalCenter
                    unit: win.u
                    reducedMotion: win.still
                    onChosen: id => win.say(qsTr("Put %1 games in %2").arg(library.lineup("").find(c => c.id === id).label)
                                                                      .arg(library.romsPath + "/" + id))
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("The drawer is empty")
                    color: theme.foreground
                    font.family: win.serif
                    font.pixelSize: Math.round(44 * win.u)
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: qsTr("Put your games in %1, one folder per system: %2 and %3. They'll appear here on their own.").arg(library.romsPath)
                        .arg(library.lineup("").slice(0, -1).map(c => c.id).join(", ")).arg(library.lineup("").slice(-1)[0].id)
                    color: theme.foreground
                    opacity: 0.66
                    font.pixelSize: Math.round(19 * win.u)
                    lineHeight: 1.3
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18 * win.u
                text: win.toast
                visible: win.toast !== ""
                color: theme.foreground
                opacity: 0.8
                font.pixelSize: Math.round(16 * win.u)
            }
        }

        // A click anywhere else puts the box back.
        MouseArea {
            anchors.fill: parent
            enabled: win.inHand
            onClicked: win.putDown()
        }

        CatalogCard {
            x: (parent.width - width) / 2 - (discs > 1 ? 120 * win.u * shown : 0)
            y: 178 * win.u + (510 * win.u - height) / 2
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
            held: win.confirmDown
            onLeaving: win.launching = true
            onLaunch: win.startGame()
        }

        NoteOverlay {
            anchors.fill: parent
            unit: win.u
            reducedMotion: win.still
            shown: win.overlay === "help"

            Column {
                spacing: 12 * win.u
                Text {
                    text: qsTr("Finding your way around")
                    color: theme.foreground
                    font.family: win.serif
                    font.pixelSize: Math.round(30 * win.u)
                    bottomPadding: 10 * win.u
                }
                Repeater {
                    model: [
                        [qsTr("Choose a game"), qsTr("D-pad or stick"), "← →"],
                        [qsTr("Play"), gamepad.nintendoLayout ? qsTr("A button") : qsTr("Bottom button"), "Enter"],
                        [qsTr("Hold it a moment first"), qsTr("Keep holding"), "Enter"],
                        [qsTr("Turn the box over"), qsTr("Left button"), "D"],
                        [qsTr("Favourite, from the back"), qsTr("Top button"), "F"],
                        [qsTr("Change console"), qsTr("Up or down"), "↑ ↓"],
                        [qsTr("Jump to the next family"), qsTr("Shoulders"), "Tab"],
                        [qsTr("Search"), qsTr("Select"), "/"],
                        [qsTr("Music"), qsTr("Top button"), "M"],
                        [qsTr("This help"), qsTr("Start"), "F1"],
                        [qsTr("Close the drawer"), gamepad.nintendoLayout ? qsTr("B button") : qsTr("Right button"), "Q"],
                        [qsTr("Leave a game"), qsTr("Hold Select + Start"), ""],
                        [qsTr("Game menu, in RetroArch"), qsTr("Home button"), ""]
                    ]
                    delegate: Row {
                        required property var modelData
                        spacing: 28 * win.u
                        Text { width: 270 * win.u; text: modelData[0]; color: theme.foreground; font.pixelSize: Math.round(18 * win.u) }
                        Text { width: 240 * win.u; text: modelData[1]; color: theme.foreground; opacity: 0.66; font.pixelSize: Math.round(18 * win.u) }
                        Text { width: 80 * win.u; text: modelData[2]; color: theme.foreground; opacity: 0.66; font.family: win.mono; font.pixelSize: Math.round(16 * win.u) }
                    }
                }
            }
        }

        NoteOverlay {
            anchors.fill: parent
            unit: win.u
            reducedMotion: win.still
            shown: win.overlay === "quit"

            Column {
                spacing: 22 * win.u
                Text {
                    text: qsTr("Close the drawer?")
                    color: theme.foreground
                    font.family: win.serif
                    font.pixelSize: Math.round(30 * win.u)
                }
                Row {
                    spacing: 30 * win.u
                    PadHint { position: win.confirmButton; keyLabel: "Enter"; label: qsTr("Close"); unit: win.u }
                    PadHint { position: win.backButton; keyLabel: "Esc"; label: qsTr("Stay"); unit: win.u }
                }
            }
        }

        NoteOverlay {
            anchors.fill: parent
            unit: win.u
            reducedMotion: win.still
            shown: win.overlay === "error"

            Column {
                spacing: 18 * win.u
                Text {
                    text: qsTr("That game didn't start")
                    color: theme.foreground
                    font.family: win.serif
                    font.pixelSize: Math.round(30 * win.u)
                }
                Text {
                    width: Math.min(760 * win.u, win.width * 0.65)
                    text: launcher.lastError
                    wrapMode: Text.Wrap
                    color: theme.foreground
                    opacity: 0.78
                    font.pixelSize: Math.round(18 * win.u)
                    lineHeight: 1.3
                }
                PadHint { position: win.confirmButton; keyLabel: "Enter"; label: qsTr("Okay"); unit: win.u }
            }
        }
    }
}
