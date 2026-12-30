import QtQuick
import "."

Rectangle {
    id: root

    property int value: 0
    property bool dimmed: false

    signal moved(int value)

    readonly property real fraction: Math.min(Math.max(value / 100, 0), 1)

    height: 6
    radius: 3
    color: "transparent"
    border.width: 1
    border.color: Theme.controlOutline

    Rectangle {
        width: parent.width * root.fraction
        height: parent.height
        radius: 3
        color: root.dimmed ? Qt.rgba(1, 1, 1, 0.30) : Theme.accent

        Behavior on width { NumberAnimation { duration: 100 } }
    }

    Rectangle {
        x: parent.width * root.fraction - 7
        y: -4
        width: 14
        height: 14
        radius: 7
        color: Theme.iconPrimary

        Behavior on x { NumberAnimation { duration: 100 } }
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -8
        anchors.bottomMargin: -8
        cursorShape: Qt.PointingHandCursor

        function update(mouse) {
            var v = Math.round(mouse.x / width * 100);
            v = Math.max(0, Math.min(100, v));
            root.moved(v);
        }

        onPressed: mouse => update(mouse)
        onPositionChanged: mouse => {
            if (pressed) update(mouse);
        }
    }
}
