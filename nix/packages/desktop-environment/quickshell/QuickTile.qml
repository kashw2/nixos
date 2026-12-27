import QtQuick
import "."

// One toggle in the quick-settings panel: an icon, a title and a status
// line. Clicking the tile emits clicked(). With hasDetails, a `›` on the
// right edge emits detailsClicked() instead, to open the detail popup.
// `enabled` is Item's own, true by default: a disabled tile is dimmed and
// takes no clicks.
Rectangle {
    id: tile

    property string title: ""
    property string status: ""
    property bool active: false
    property bool hasDetails: false
    default property alias icon: iconSlot.data

    signal clicked()
    signal detailsClicked()

    implicitWidth: 200
    implicitHeight: 52
    radius: 14
    color: tile.active ? Theme.accent : "transparent"
    border.width: tile.active ? 0 : 1
    border.color: bodyArea.containsMouse || detailsArea.containsMouse ? Theme.controlOutlineHover : Theme.controlOutline
    opacity: tile.enabled ? 1 : 0.5

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Item {
        id: iconSlot
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        height: 20
    }

    Column {
        anchors.left: iconSlot.right
        anchors.leftMargin: 12
        anchors.right: tile.hasDetails ? detailsArea.left : parent.right
        anchors.rightMargin: tile.hasDetails ? 0 : 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            text: tile.title
            color: tile.active ? Theme.textOnAccent : Theme.text
            font.pixelSize: Theme.fontBody
            font.bold: true
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: tile.status
            color: tile.active ? Theme.textOnAccent : Theme.textDim
            font.pixelSize: Theme.fontLabel
            elide: Text.ElideRight
        }
    }

    // The tile body, left of the `›` when there is one.
    MouseArea {
        id: bodyArea
        hoverEnabled: true
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: tile.hasDetails ? detailsArea.left : parent.right
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }

    MouseArea {
        id: detailsArea
        visible: tile.hasDetails
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 24
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.detailsClicked()

        Text {
            anchors.centerIn: parent
            text: "›"
            color: tile.active ? Theme.textOnAccent : Theme.textDim
            font.pixelSize: 18
        }
    }
}
