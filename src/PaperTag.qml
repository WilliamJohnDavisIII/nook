import QtQuick

// A slip of paper with a few words on it.
Rectangle {
    id: tag
    property string text: ""
    property real unit: 1
    property real size: 27
    property real lit: 1
    property real widest: 1100 * unit
    width: Math.min(widest, words.implicitWidth + 30 * unit)
    height: words.height + 14 * unit
    radius: 2 * unit
    color: Qt.rgba(0.90 * lit, 0.79 * lit, 0.59 * lit, 1)
    border.color: Qt.rgba(0.70 * lit, 0.58 * lit, 0.40 * lit, 1)
    border.width: Math.max(1, unit)
    antialiasing: true
    SoftShadow { z: -1; opacity: 0.55; foot: 6 * tag.unit; head: 6 * tag.unit; room: 12 * tag.unit; x: -room; y: 3 * tag.unit - room; width: parent.width + room * 2; height: parent.height + room * 2 }
    Ink { id: words; unit: tag.unit; size: tag.size; text: tag.text; width: tag.widest - 30 * tag.unit < implicitWidth ? tag.widest - 30 * tag.unit : implicitWidth; elide: Text.ElideRight; anchors.centerIn: parent; anchors.verticalCenterOffset: 2 * tag.unit }
}
