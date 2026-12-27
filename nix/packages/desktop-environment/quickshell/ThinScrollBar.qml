import QtQuick
import QtQuick.Controls
import "."

ScrollBar {
    id: root

    policy: ScrollBar.AsNeeded
    padding: 0
    implicitWidth: 4

    contentItem: Rectangle {
        implicitWidth: 4
        radius: 2
        // size is the visible fraction of the content; below 1 the content
        // overflows, so only then is there a handle to draw.
        visible: root.size < 1.0
        color: Qt.rgba(1, 1, 1, 0.20)
    }

    background: Item {}
}
