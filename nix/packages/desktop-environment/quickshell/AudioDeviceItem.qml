import QtQuick
import "."

Rectangle {
    id: root

    required property var modelData
    // Draws a hairline in the middle of the caller's 4 px list spacing.
    property bool divider: false
    signal activated(string deviceId)

    width: parent.width
    height: 28
    radius: 14
    color: modelData.isDefault ? Theme.accent : "transparent"
    border.width: !modelData.isDefault && hoverArea.containsMouse ? 1 : 0
    border.color: Theme.controlOutline

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Rectangle {
        visible: root.divider
        x: 0
        y: root.height + 1
        width: root.width
        height: 1
        color: Theme.hairline
    }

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
