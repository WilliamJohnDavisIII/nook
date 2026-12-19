import QtQuick

// All, Nintendo, PlayStation and so on. A soft row of words, with a line under
// the one you're on, and a count so an empty shelf explains itself. Under it,
// when a family has games on more than one system, a quieter row of those systems.
Item {
    id: tabs
    property real unit: 1
    property bool reducedMotion: false
    signal chosen(string id)

    // Laid out by the top row alone, so the row under it can come and go
    // without moving anything else.
    implicitWidth: familyRow.implicitWidth
    implicitHeight: 44 * unit
    width: implicitWidth
    height: implicitHeight

    readonly property string family: library.familyOf(library.shelf)

    component Tab: Item {
        id: tab
        required property var modelData
        property bool active: false
        property real size: 18
        width: labelRow.implicitWidth
        height: size * 2.45 * tabs.unit

        Row {
            id: labelRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7 * tabs.unit

            Text {
                id: label
                text: tab.modelData.label
                color: theme.foreground
                opacity: tab.active ? 1 : tab.modelData.count > 0 ? 0.62 : 0.34
                font.pixelSize: Math.round(tab.size * tabs.unit)
                font.weight: tab.active ? Font.Medium : Font.Normal
                Behavior on opacity { enabled: !tabs.reducedMotion; NumberAnimation { duration: 180 } }
            }
            Text {
                anchors.baseline: label.baseline
                text: tab.modelData.count
                color: theme.foreground
                opacity: tab.active ? 0.6 : 0.3
                font.pixelSize: Math.round(tab.size * 0.67 * tabs.unit)
                font.family: "JetBrainsMono Nerd Font"
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            height: Math.max(tab.size > 16 ? 2 : 1, (tab.size > 16 ? 2 : 1.5) * tabs.unit)
            width: tab.active ? parent.width : 0
            color: theme.foreground
            Behavior on width { enabled: !tabs.reducedMotion; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: tabs.chosen(tab.modelData.id)
        }
    }

    Row {
        id: familyRow
        spacing: 34 * tabs.unit

        Repeater {
            model: library.shelves
            delegate: Tab {
                // A system's family stays underlined while you're on the system.
                active: modelData.id === "" ? library.shelf === "" : modelData.id === "family:" + tabs.family
            }
        }
    }

    Row {
        id: systemRow
        y: familyRow.height + 4 * tabs.unit
        spacing: 26 * tabs.unit
        opacity: library.systemShelves.length > 0 ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { enabled: !tabs.reducedMotion; NumberAnimation { duration: 200 } }

        Repeater {
            model: library.systemShelves
            delegate: Tab {
                size: 15
                active: modelData.id === library.shelf
            }
        }
    }
}
