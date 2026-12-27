import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Polkit
import QtQuick
import "."

// Polkit authentication agent. While a request is active, a password dialog
// is shown on the focused monitor and holds the keyboard until it ends.
Scope {
    id: root

    property var targetScreen: null
    property bool showing: false

    function focusedScreen() {
        var screens = Quickshell.screens;
        var monitor = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.monitor : null;
        if (monitor) {
            for (var i = 0; i < screens.length; i++) {
                if (screens[i].name === monitor.name) return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    PolkitAgent {
        id: agent

        // Pick the screen before the dialog is created so it never moves.
        onIsActiveChanged: {
            if (isActive) root.targetScreen = root.focusedScreen();
            root.showing = isActive;
        }
    }

    LazyLoader {
        active: root.showing

        PanelWindow {
            id: dialog

            readonly property var flow: agent.flow
            property string errorText: ""
            property bool shown: false

            function submit() {
                if (!flow || !flow.isResponseRequired) return;
                errorText = "";
                flow.submit(field.text);
                field.text = "";
            }

            function cancel() {
                if (flow) flow.cancelAuthenticationRequest();
            }

            screen: root.targetScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            WlrLayershell.namespace: "quickshell-polkit"

            Component.onCompleted: {
                shown = true;
                field.focusInput();
            }

            Connections {
                target: dialog.flow
                function onAuthenticationFailed() {
                    dialog.errorText = "Authentication failed. Try again.";
                }
                function onIsResponseRequiredChanged() {
                    if (dialog.flow.isResponseRequired) field.focusInput();
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.4)
                opacity: dialog.shown ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: Theme.animPopup; easing.type: Easing.OutCubic } }

                // Swallow clicks outside the card; only Cancel/Escape dismiss.
                MouseArea { anchors.fill: parent }
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 340
                height: content.implicitHeight + 32
                radius: 18
                color: Theme.panelBg
                border.width: 1
                border.color: Theme.hairline
                opacity: dialog.shown ? 1 : 0
                scale: dialog.shown ? 1 : 0.96

                Behavior on opacity { NumberAnimation { duration: Theme.animPopup; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: Theme.animPopup; easing.type: Easing.OutCubic } }

                // Keys the password field doesn't consume bubble up to here.
                Keys.onEscapePressed: dialog.cancel()
                Keys.onEnterPressed: dialog.submit()

                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 24
                    height: 1
                    color: Theme.hairlineTop
                }

                Column {
                    id: content
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 16
                    }
                    spacing: 8

                    Text {
                        text: "Authentication required"
                        color: Theme.text
                        font.pixelSize: Theme.fontTitle
                        font.bold: true
                    }

                    Text {
                        width: parent.width
                        text: dialog.flow?.message ?? ""
                        color: Theme.textDim
                        font.pixelSize: Theme.fontBody
                        wrapMode: Text.Wrap
                    }

                    Text {
                        width: parent.width
                        text: "as " + (dialog.flow?.selectedIdentity?.displayName ?? "")
                        color: Theme.textDim
                        font.pixelSize: Theme.fontCaption
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        visible: text !== ""
                        text: dialog.flow?.supplementaryMessage ?? ""
                        color: dialog.flow?.supplementaryIsError ? Theme.accentDanger : Theme.textDim
                        font.pixelSize: Theme.fontLabel
                        wrapMode: Text.Wrap
                    }

                    Text {
                        width: parent.width
                        visible: dialog.errorText !== ""
                        text: dialog.errorText
                        color: Theme.accentDanger
                        font.pixelSize: Theme.fontLabel
                    }

                    Text {
                        text: dialog.flow?.isResponseRequired ? dialog.flow.inputPrompt.trim() : "Please wait…"
                        color: Theme.textDim
                        font.pixelSize: Theme.fontLabel
                    }

                    InputField {
                        id: field
                        width: parent.width
                        echoMode: dialog.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                        onAccepted: dialog.submit()
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: 6

                        ActionButton {
                            width: 64
                            label: "Cancel"
                            onClicked: dialog.cancel()
                        }

                        Rectangle {
                            id: authenticateButton
                            width: 92
                            height: 24
                            radius: 10
                            color: authHover.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent
                            opacity: dialog.flow?.isResponseRequired ? 1.0 : 0.5

                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            Text {
                                anchors.centerIn: parent
                                text: "Authenticate"
                                color: Theme.textOnAccent
                                font.pixelSize: Theme.fontLabel
                            }

                            MouseArea {
                                id: authHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: dialog.flow?.isResponseRequired ? Qt.PointingHandCursor : Qt.BusyCursor
                                onClicked: dialog.submit()
                            }
                        }
                    }
                }
            }
        }
    }
}
