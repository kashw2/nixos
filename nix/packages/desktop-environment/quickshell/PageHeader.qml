import QtQuick
import "."

// The top row of a quick-panel page: a back button to the main page, the
// page's title, and an optional control on the right. Children go in the
// right-hand row: PageHeader { title: "Wi-Fi"; ToggleSwitch { ... } }.
Item {
    id: header

    required property string title
    default property alias trailing: trailingRow.data

    width: parent ? parent.width : 0
    height: 32

    Rectangle {
        id: backButton
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        radius: 10
        color: backHover.containsMouse ? Theme.panelTile : "transparent"

        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Text {
            anchors.centerIn: parent
            text: "‹"
            color: Theme.text
            font.pixelSize: 18
        }

        MouseArea {
            id: backHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Popups.showQuickPage("main")
        }
    }

    Text {
        anchors.left: backButton.right
        anchors.leftMargin: 8
        anchors.right: trailingRow.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: header.title
        color: Theme.text
        font.pixelSize: Theme.fontTitle
        font.bold: true
        elide: Text.ElideRight
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
}
