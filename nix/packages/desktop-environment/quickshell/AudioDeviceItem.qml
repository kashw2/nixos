import QtQuick
import "."

Rectangle {
    id: root

    required property var modelData
    signal activated(string deviceId)

    width: parent.width
    height: 28
    radius: 14
    color: modelData.isDefault ? Theme.accent
         : hoverArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14)
         : Theme.panelTile

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 6

        Rectangle {
            width: 8
            height: 8
            radius: 4
            color: root.modelData.isDefault ? Theme.textOnAccent : Theme.textDim
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            text: root.modelData.name
            color: root.modelData.isDefault ? Theme.textOnAccent : Theme.text
            font.pixelSize: Theme.fontLabel
            font.bold: root.modelData.isDefault
            elide: Text.ElideRight
            width: parent.width - 26
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (!root.modelData.isDefault) root.activated(root.modelData.id);
        }
    }
}
