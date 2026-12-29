import QtQuick
import "."

Rectangle {
    id: root

    property string label: ""
    property bool busy: false
    property bool bold: false
    // The fill, and the fill under the pointer. The defaults are outline only.
    property color baseColor: "transparent"
    property color hoverColor: "transparent"
    // The accent buttons (AuthDialog, WifiPage, WeatherPage) set outlined: false.
    property bool outlined: true
    property color textColor: Theme.text

    signal clicked()

    width: 56
    height: 24
    radius: 10
    color: hover.containsMouse ? root.hoverColor : root.baseColor
    border.width: root.outlined ? 1 : 0
    border.color: hover.containsMouse ? Theme.controlOutlineHover : Theme.controlOutline
    opacity: root.busy ? 0.5 : 1.0

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Text {
        anchors.centerIn: parent
        text: root.label
        color: root.textColor
        font.pixelSize: Theme.fontLabel
        font.bold: root.bold
    }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.busy ? Qt.BusyCursor : Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
