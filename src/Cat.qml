import QtQuick

// The tabby, asleep. It breathes, slowly; now and then an ear or the tip of its tail has a
// dream of its own. It never moves house while you're looking.
Thing {
    id: cat
    name: "cat"
    shadow: 0
    property bool still: false

    SequentialAnimation on breath {
        running: !cat.still
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 1500; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 180 }
        NumberAnimation { to: 0; duration: 1900; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 620 }
    }
    Timer {
        running: !cat.still
        interval: 7000
        repeat: true
        onTriggered: {
            interval = 6000 + Math.random() * 16000
            if (Math.random() < 0.6) flick.restart()
            else sweep.restart()
        }
    }
    SequentialAnimation {
        id: flick
        NumberAnimation { target: cat; property: "ear"; to: 1; duration: 70; easing.type: Easing.OutQuad }
        NumberAnimation { target: cat; property: "ear"; to: 0; duration: 130; easing.type: Easing.InOutQuad }
        PauseAnimation { duration: 90 }
        NumberAnimation { target: cat; property: "ear"; to: 0.7; duration: 60; easing.type: Easing.OutQuad }
        NumberAnimation { target: cat; property: "ear"; to: 0; duration: 190; easing.type: Easing.InOutQuad }
    }
    SequentialAnimation {
        id: sweep
        NumberAnimation { target: cat; property: "tail"; to: 1; duration: 520; easing.type: Easing.InOutSine }
        NumberAnimation { target: cat; property: "tail"; to: 0; duration: 760; easing.type: Easing.InOutSine }
    }
    // A touch, and the ear knows.
    MouseArea { anchors.fill: parent; onClicked: if (!cat.still) flick.restart() }
}
