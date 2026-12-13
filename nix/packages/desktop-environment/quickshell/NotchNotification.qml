import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "."

Variants {
    id: root

    model: Quickshell.screens

    PanelWindow {
        id: notchWindow
        required property var modelData
        screen: modelData

        // The history entry being shown, and its live Notification while
        // that's still open. Text follows the live one, as a sender can
        // replace a notification's contents in place.
        readonly property var notif: NotificationService.toastNotification
        readonly property var live: notif ? notif.notification : null
        readonly property var content: live || notif
        property bool expanded: false
        readonly property bool wantVisible: (NotificationService.toastVisible || expanded) && notif !== null && Popups.activePopup !== "notif"

        visible: wantVisible || notch.y > -notch.height

        anchors {
            top: true
        }
        margins {
            top: 41
        }
        implicitWidth: 320
        implicitHeight: 240
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: notch }

        Rectangle {
            id: notch
            width: parent.width
            height: notchContent.implicitHeight + 20
            radius: 12
            color: Theme.surfaceBg
            clip: true

            y: notchWindow.wantVisible ? 0 : -height

            Behavior on y {
                NumberAnimation {
                    duration: notchWindow.wantVisible ? 280 : 200
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on height {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutQuad
                }
            }

            RowLayout {
                id: notchContent
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 12
                    rightMargin: 12
                }
                spacing: 8

                Item {
                    id: iconSlot
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    Layout.alignment: Qt.AlignVCenter

                    function ring() {
                        bell.rotation = 0;
                        bell.opacity = 1;
                        appIcon.opacity = 0;
                        wobble.restart();
                    }

                    ResultIcon {
                        id: appIcon
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        iconSize: 28
                        opacity: 0
                        imageSource: notchWindow.content ? (notchWindow.content.image || "") : ""
                        iconNames: notchWindow.content ? [notchWindow.content.appIcon || ""] : []
                        fallbackText: notchWindow.content
                            ? (notchWindow.content.appName || "?").charAt(0).toUpperCase()
                            : ""
                    }

                    BellIcon {
                        id: bell
                        anchors.centerIn: parent
                        transformOrigin: Item.Top
                        count: 0
                    }

                    SequentialAnimation {
                        id: wobble
                        SequentialAnimation {
                            loops: 2
                            NumberAnimation { target: bell; property: "rotation"; to: 18; duration: 90; easing.type: Easing.OutQuad }
                            NumberAnimation { target: bell; property: "rotation"; to: -14; duration: 140; easing.type: Easing.InOutQuad }
                            NumberAnimation { target: bell; property: "rotation"; to: 10; duration: 140; easing.type: Easing.InOutQuad }
                            NumberAnimation { target: bell; property: "rotation"; to: -6; duration: 130; easing.type: Easing.InOutQuad }
                            NumberAnimation { target: bell; property: "rotation"; to: 3; duration: 120; easing.type: Easing.InOutQuad }
                            NumberAnimation { target: bell; property: "rotation"; to: 0; duration: 100; easing.type: Easing.InQuad }
                        }
                        PauseAnimation { duration: 180 }
                        ParallelAnimation {
                            NumberAnimation { target: bell; property: "opacity"; to: 0; duration: 200 }
                            NumberAnimation { target: appIcon; property: "opacity"; to: 1; duration: 200 }
                        }
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: notchWindow.content ? (notchWindow.content.appName || "Notification") : ""
                        color: Theme.textDim
                        font.pixelSize: Theme.fontCaption
                        width: parent.width
                        elide: Text.ElideRight
                    }

                    Text {
                        text: notchWindow.content ? (notchWindow.content.summary || "") : ""
                        color: Theme.text
                        font.pixelSize: Theme.fontBody
                        font.bold: true
                        width: parent.width
                        wrapMode: Text.WordWrap
                        elide: notchWindow.expanded ? Text.ElideNone : Text.ElideRight
                        maximumLineCount: notchWindow.expanded ? 99 : 2
                    }

                    Text {
                        visible: notchWindow.expanded && (notchWindow.content ? (notchWindow.content.body || "") !== "" : false)
                        text: notchWindow.content ? (notchWindow.content.body || "") : ""
                        color: Theme.textDim
                        font.pixelSize: Theme.fontLabel
                        width: parent.width
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                        maximumLineCount: 6
                    }

                    NotificationActions {
                        id: toastActions
                        width: parent.width
                        topPadding: 6
                        notification: notchWindow.live
                        onInvoked: {
                            notchWindow.expanded = false;
                            NotificationService.toastVisible = false;
                        }
                    }
                }
            }

            // Below the content so the action buttons get their own clicks.
            // A left click runs the default action if there is one; otherwise,
            // or on a right click, it expands the body.
            MouseArea {
                anchors.fill: parent
                z: -1
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton && toastActions.invokeDefault()) return;
                    notchWindow.expanded = !notchWindow.expanded;
                }
            }
        }

        Connections {
            target: NotificationService
            function onToastSeqChanged() {
                notchWindow.expanded = false;
                iconSlot.ring();
            }
        }

        HyprlandFocusGrab {
            active: notchWindow.expanded
            windows: [notchWindow]
            onCleared: {
                notchWindow.expanded = false;
                NotificationService.toastVisible = false;
            }
        }
    }
}
