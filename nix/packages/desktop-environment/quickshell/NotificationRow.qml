import QtQuick
import "."

// One row of the Notifications page: a round icon ring, the summary with the
// app name and age beside it, the body (two lines at most) and the
// notification's action pills. A hairline separates it from the next row.
Item {
    id: root

    required property var modelData
    required property int index

    property bool selected: false
    // True on the final row, which has no hairline beneath it.
    property bool last: false
    property string age: ""

    signal clicked()
    signal dismissed()

    // Runs the notification's default action. False when it has none.
    function invokeDefault() {
        return actionRow.invokeDefault();
    }

    implicitHeight: Math.max(44,
        (actionRow.visible ? actionRow.y + actionRow.implicitHeight : (bodyText.text === "" ? 22 : 26 + bodyText.implicitHeight)) + 8)

    MouseArea {
        id: rowHover
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: root.selected && actionRow.defaultAction === null ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    Rectangle {
        id: ring
        y: 8
        width: 28
        height: 28
        radius: 14
        color: "transparent"
        border.width: 1
        border.color: root.selected ? Theme.accent : Theme.controlOutline

        ResultIcon {
            anchors.centerIn: parent
            iconSize: 16
            desktopEntryId: root.modelData.desktopEntry
            desktopAppName: root.modelData.appName
            imageSource: root.modelData.image
            iconNames: [root.modelData.appIcon]
            fallbackText: root.modelData.appName.charAt(0).toUpperCase()
            fallbackColor: Theme.text
        }
    }

    Text {
        id: summaryText
        x: 40
        y: 8
        width: Math.min(implicitWidth, root.width - 40 - 24)
        text: root.modelData.summary
        color: Theme.text
        font.pixelSize: Theme.fontBody
        font.bold: true
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    Text {
        x: summaryText.x + summaryText.width + 10
        anchors.baseline: summaryText.baseline
        width: Math.max(0, root.width - 24 - x)
        text: root.modelData.appName + " · " + root.age
        color: Theme.textDim
        font.pixelSize: Theme.fontCaption
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    Text {
        id: bodyText
        x: 40
        y: 26
        width: root.width - 40 - 24
        visible: root.modelData.body !== ""
        text: root.modelData.body
        color: Theme.textDim
        font.pixelSize: Theme.fontBody
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }

    NotificationActions {
        id: actionRow
        x: 40
        y: root.modelData.body !== "" ? 26 + bodyText.implicitHeight + 4 : 30
        width: root.width - 40 - 24
        spacing: 8
        buttonHeight: 22
        buttonRadius: 11
        buttonTextColor: Theme.textDim
        notification: root.modelData.notification || null
    }

    Item {
        x: root.width - 16
        y: 7
        width: 16
        height: 16
        visible: root.selected || rowHover.containsMouse || dismissHover.containsMouse

        Text {
            anchors.centerIn: parent
            text: "×"
            color: Theme.iconDim
            font.pixelSize: 12
        }

        MouseArea {
            id: dismissHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismissed()
        }
    }

    Rectangle {
        x: 40
        y: root.height - 1
        width: root.width - 40
        height: 1
        color: Theme.hairline
        visible: !root.last
    }
}
