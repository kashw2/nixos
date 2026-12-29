import QtQuick
import "."

Rectangle {
    id: root

    property bool active: false
    signal clicked()

    // The SoundPage headers are RowLayouts, which size items by implicit size.
    implicitWidth: 36
    implicitHeight: 20
    width: 36
    height: 20
    radius: 10
    color: active ? Theme.accent : "transparent"
    border.width: root.active ? 0 : 1
    border.color: Theme.controlOutline

    Behavior on color { ColorAnimation { duration: 200 } }

    Rectangle {
        id: knob
        width: 16
        height: 16
        radius: height / 2
        color: Theme.iconPrimary
        anchors.verticalCenter: parent.verticalCenter
        x: root.active ? root.width - width - 2 : 2

        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
