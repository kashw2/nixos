import QtQuick
import "."

Rectangle {
    id: root

    property string label: ""
    property bool busy: false
    // The fill, and the fill under the pointer. The defaults are outline only.
    property color baseColor: "transparent"
    property color hoverColor: "transparent"
    // A caller that passes an accent or danger baseColor sets outlined: false.
    property bool outlined: true
    // The label colour and the outline colours. The defaults are the standard look.
    property color textColor: Theme.text
    property color outlineColor: Theme.controlOutline
    property color outlineHoverColor: Theme.controlOutlineHover

    signal clicked()

    width: 56
    height: 24
    radius: 10
    color: hover.containsMouse ? root.hoverColor : root.baseColor
    border.width: root.outlined ? 1 : 0
    border.color: hover.containsMouse ? root.outlineHoverColor : root.outlineColor
    opacity: root.busy ? 0.5 : 1.0

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Text {
        anchors.centerIn: parent
        text: root.label
        color: root.textColor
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
