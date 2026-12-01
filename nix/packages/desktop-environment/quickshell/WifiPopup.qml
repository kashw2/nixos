import Quickshell
import Quickshell.Networking
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "."

Variants {
    id: root
    model: Popups.popupScreens("wifi")

    function connectPsk(network) {
        if (NetworkService.passwordInput.length === 0) return;
        network.connectWithPsk(NetworkService.passwordInput);
        NetworkService.selectedNetworkName = "";
        NetworkService.passwordInput = "";
        Popups.closePopup();
    }

    function connectEap(network) {
        if (NetworkService.eapIdentityInput.length === 0
            || NetworkService.eapPasswordInput.length === 0
            || NetworkService.eapConnecting) return;
        NetworkService.eapConnecting = true;
        NetworkService.eapError = "";
        NetworkService.startEapConnection(network.name, NetworkService.eapIdentityInput, NetworkService.eapPasswordInput);
    }

    BasePopup {
        popupName: "wifi"

        onCleared: {
            NetworkService.selectedNetworkName = "";
            NetworkService.passwordInput = "";
            NetworkService.eapIdentityInput = "";
            NetworkService.eapPasswordInput = "";
            NetworkService.eapError = "";
            NetworkService.eapConnecting = false;
        }

    HeaderWithToggle {
        title: "WiFi"
        active: Networking.wifiEnabled
        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
    }

    SectionSeparator { color: Theme.surfaceSubtle }

    // Ethernet connected section
    Text {
        text: "Ethernet"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        font.bold: true
        visible: NetworkService.ethernetConnected
    }

    Rectangle {
        visible: NetworkService.ethernetConnected
        width: parent.width
        height: 36
        radius: 6
        color: ethHover.containsMouse ? Theme.surfaceActive : Theme.surfaceBg

        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: NetworkService.ethernetInterface ? NetworkService.ethernetInterface : "Ethernet"
                color: Theme.text
                font.pixelSize: Theme.fontTitle
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: "Connected"
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
            }
        }

        MouseArea {
            id: ethHover
            anchors.fill: parent
            hoverEnabled: true
        }
    }

    SectionSeparator {
        visible: NetworkService.ethernetConnected
        color: Theme.surfaceSubtle
    }

    // WiFi connected section
    Text {
        text: "Connected"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        font.bold: true
        visible: Networking.wifiEnabled && NetworkService.connectedNetwork !== null
    }

    Rectangle {
        visible: Networking.wifiEnabled && NetworkService.connectedNetwork !== null
        width: parent.width
        height: 36
        radius: 6
        color: currentNetHover.containsMouse ? Theme.surfaceActive : Theme.surfaceBg

        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            Text {
                text: NetworkService.connectedNetwork ? NetworkService.connectedNetwork.name : ""
                color: Theme.text
                font.pixelSize: Theme.fontTitle
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: NetworkService.connectedNetwork ? Math.round(NetworkService.connectedNetwork.signalStrength * 100) + "%" : ""
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
            }
        }

        MouseArea {
            id: currentNetHover
            anchors.fill: parent
            hoverEnabled: true
        }
    }

    SectionSeparator {
        visible: Networking.wifiEnabled && NetworkService.connectedNetwork !== null
        color: Theme.surfaceSubtle
    }

    // Available networks header
    Text {
        text: "Available"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        font.bold: true
        visible: Networking.wifiEnabled
    }

    // Network list
    Flickable {
        ScrollBar.vertical: ThinScrollBar {}
        visible: Networking.wifiEnabled
        width: parent.width
        height: Math.min(contentHeight, 250)
        contentHeight: networkColumn.implicitHeight
        clip: true

        Column {
            id: networkColumn
            width: parent.width
            spacing: 2

            Repeater {
                model: NetworkService.wifiDev ? NetworkService.wifiDev.networks : []

                delegate: Column {
                    required property var modelData
                    width: networkColumn.width
                    visible: !modelData.connected

                    Rectangle {
                        id: netItem
                        property bool hovered: false
                        property bool isSelected: NetworkService.selectedNetworkName === modelData.name

                        width: parent.width
                        height: 36
                        radius: 6
                        color: hovered ? Theme.surfaceBg
                            : isSelected ? Theme.surfaceSubtle
                            : "transparent"

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: modelData.name
                                color: Theme.text
                                font.pixelSize: Theme.fontTitle
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: modelData.security !== WifiSecurityType.None && !modelData.known
                                text: "\ud83d\udd12"
                                font.pixelSize: Theme.fontCaption
                            }

                            Text {
                                text: Math.round(modelData.signalStrength * 100) + "%"
                                color: Theme.textDim
                                font.pixelSize: Theme.fontLabel
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: netItem.hovered = true
                            onExited: netItem.hovered = false
                            onClicked: {
                                if (modelData.known) {
                                    modelData.connect();
                                    Popups.closePopup();
                                } else if (modelData.security === WifiSecurityType.WpaEap || modelData.security === WifiSecurityType.Wpa2Eap) {
                                    NetworkService.selectedNetworkName = modelData.name;
                                    NetworkService.eapIdentityInput = "";
                                    NetworkService.eapPasswordInput = "";
                                    NetworkService.eapError = "";
                                    NetworkService.eapConnecting = false;
                                    eapIdentityField.forceActiveFocus();
                                } else {
                                    NetworkService.selectedNetworkName = modelData.name;
                                    NetworkService.passwordInput = "";
                                    pskField.forceActiveFocus();
                                }
                            }
                        }
                    }

                    // Password input row
                    Rectangle {
                        visible: NetworkService.selectedNetworkName === modelData.name && !modelData.known && modelData.security !== WifiSecurityType.WpaEap && modelData.security !== WifiSecurityType.Wpa2Eap
                        width: parent.width
                        height: visible ? 36 : 0
                        radius: 6
                        color: Theme.surfaceSubtle

                        Behavior on height { NumberAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            InputField {
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                onTextChanged: NetworkService.passwordInput = text
                                onAccepted: root.connectPsk(modelData)
                            }

                            ActionButton {
                                label: "Connect"
                                onClicked: root.connectPsk(modelData)
                            }
                        }
                    }

                    // EAP credentials form
                    Rectangle {
                        visible: NetworkService.selectedNetworkName === modelData.name && !modelData.known && (modelData.security === WifiSecurityType.WpaEap || modelData.security === WifiSecurityType.Wpa2Eap)
                        width: parent.width
                        height: visible ? eapColumn.implicitHeight + 16 : 0
                        radius: 6
                        color: Theme.surfaceSubtle
                        clip: true

                        Behavior on height { NumberAnimation { duration: Theme.animFast } }

                        Column {
                            id: eapColumn
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            spacing: 6

                            // Identity/username field
                            InputField {
                                width: parent.width
                                placeholder: "Identity"
                                onTextChanged: NetworkService.eapIdentityInput = text
                                onAccepted: eapPasswordField.focusInput()
                            }

                            // Password field
                            InputField {
                                id: eapPasswordField
                                width: parent.width
                                echoMode: TextInput.Password
                                placeholder: "Password"
                                onTextChanged: NetworkService.eapPasswordInput = text
                                onAccepted: root.connectEap(modelData)
                            }

                            // Connect button and status row
                            RowLayout {
                                width: parent.width
                                spacing: 6

                                Text {
                                    visible: NetworkService.eapConnecting
                                    text: "Connecting..."
                                    color: Theme.textDim
                                    font.pixelSize: Theme.fontLabel
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: NetworkService.eapError !== "" && !NetworkService.eapConnecting
                                    text: NetworkService.eapError
                                    color: "#ff6b6b"
                                    font.pixelSize: Theme.fontLabel
                                    Layout.fillWidth: true
                                }

                                Item {
                                    visible: !NetworkService.eapConnecting && NetworkService.eapError === ""
                                    Layout.fillWidth: true
                                }

                                ActionButton {
                                    label: "Connect"
                                    busy: NetworkService.eapConnecting
                                    onClicked: root.connectEap(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // WiFi disabled message
    Text {
        visible: NetworkService.wifiDev !== null && !Networking.wifiEnabled
        text: "WiFi is disabled"
        color: Theme.textDim
        font.pixelSize: Theme.fontBody
    }

    // No wifi device message
    Text {
        visible: NetworkService.wifiDev === null
        text: "No WiFi adapter found"
        color: Theme.textDim
        font.pixelSize: Theme.fontBody
    }
    }
}
