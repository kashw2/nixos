import QtQuick
import "."

Rectangle {
    id: root

    property string label: ""
    property bool busy: false
    // The fill, and the fill under the pointer. The defaults are the quick
    // panel tile look.
    property color baseColor: Theme.panelTile
    property color hoverColor: Qt.rgba(1, 1, 1, 0.14)

    signal clicked()

    width: 56
    height: 24
    radius: 10
    color: hover.containsMouse ? root.hoverColor : root.baseColor
    opacity: root.busy ? 0.5 : 1.0

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Text {
        anchors.centerIn: parent
        text: root.label
        color: Theme.text
        font.pixelSize: Theme.fontLabel
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.busy ? Qt.BusyCursor : Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
