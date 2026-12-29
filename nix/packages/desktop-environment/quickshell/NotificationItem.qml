import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    id: root

    required property var modelData
    required property int index
    property bool hovered: false
    // The card and action-button fills, plain and under the pointer.
    property color cardColor: "transparent"
    property color cardHoverColor: "transparent"
    property color buttonColor: "transparent"
    property color buttonHoverColor: "transparent"
    // Draws a hairline dividerGap below the card. A caller sets dividerGap
    // to half its own list spacing.
    property bool divider: false
    property int dividerGap: 4

    signal dismissed()

    implicitHeight: itemContent.implicitHeight + 16
    radius: 8
    color: root.hovered ? root.cardHoverColor : root.cardColor
    border.width: root.hovered ? 1 : 0
    border.color: Theme.controlOutline

    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Rectangle {
        visible: root.divider
        x: 0
        y: root.height + root.dividerGap
        width: root.width
        height: 1
        color: Theme.hairline
    }

    RowLayout {
        id: itemContent
        anchors {
            fill: parent
            margins: 8
        }
        spacing: 8

        ResultIcon {
            iconSize: 32
            desktopEntryId: root.modelData.desktopEntry
            desktopAppName: root.modelData.appName
            imageSource: root.modelData.image
            iconNames: [root.modelData.appIcon]
            fallbackText: (root.modelData.appName || "?").charAt(0).toUpperCase()
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            Layout.alignment: Qt.AlignTop
        }

        Column {
            Layout.fillWidth: true
            spacing: 4

            RowLayout {
                width: parent.width

                Text {
                    text: root.modelData.appName + "  ·  " + root.modelData.time
                    color: Theme.textDim
                    font.pixelSize: Theme.fontCaption
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Rectangle {
                    width: 16
                    height: 16
                    radius: 8
                    color: "transparent"
                    border.width: dismissHover.containsMouse ? 1 : 0
                    border.color: Theme.controlOutline

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: Theme.textDim
                        font.pixelSize: Theme.fontBody
                    }

                    MouseArea {
                        id: dismissHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dismissed()
                    }
                }
            }

            Text {
                text: root.modelData.summary
                color: Theme.text
                font.pixelSize: Theme.fontBody
                font.bold: true
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: 2
            }

            Text {
                visible: root.modelData.body !== ""
                text: root.modelData.body
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: 3
            }

            NotificationActions {
                id: actionRow
                width: parent.width
                topPadding: 2
                notification: root.modelData.notification || null
                buttonColor: root.buttonColor
                buttonHoverColor: root.buttonHoverColor
            }
        }
    }

    // Clicking the notification runs its default action, if it has one.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        z: -1
        cursorShape: actionRow.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        onEntered: root.hovered = true
        onExited: root.hovered = false
        onClicked: actionRow.invokeDefault()
    }
}
