import Quickshell.Networking
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "."

// The quick panel's Wi-Fi page: the on/off toggle, the wired and wireless
// connections, and the networks in range with their password forms.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 8
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    // True when a network after this index is still listed (the connected
    // network is shown above, not in this list).
    function hasLaterListedNetwork(index) {
        if (!NetworkService.wifiDev) return false;
        var networks = NetworkService.wifiDev.networks.values;
        for (var i = index + 1; i < networks.length; i++) {
            if (!networks[i].connected) return true;
        }
        return false;
    }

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

    // Leaving the page or closing the panel drops half-typed credentials and
    // stops the scan the panel's `›` started.
    Component.onDestruction: {
        NetworkService.selectedNetworkName = "";
        NetworkService.passwordInput = "";
        NetworkService.eapIdentityInput = "";
        NetworkService.eapPasswordInput = "";
        NetworkService.eapError = "";
        NetworkService.eapConnecting = false;
        if (NetworkService.wifiDev) NetworkService.wifiDev.scannerEnabled = false;
    }

    PageHeader {
        title: "Wi-Fi"

        ToggleSwitch {
            active: Networking.wifiEnabled
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
        }
    }

    SectionSeparator {}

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
        radius: 14
        color: Theme.accent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            Text {
                text: NetworkService.ethernetInterface ? NetworkService.ethernetInterface : "Ethernet"
                color: Theme.textOnAccent
                font.pixelSize: Theme.fontTitle
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: "Connected"
                color: Theme.textOnAccent
                font.pixelSize: Theme.fontLabel
            }
        }
    }

    SectionSeparator {
        visible: NetworkService.ethernetConnected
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
        radius: 14
        color: Theme.accent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            Text {
                text: NetworkService.connectedNetwork ? NetworkService.connectedNetwork.name : ""
                color: Theme.textOnAccent
                font.pixelSize: Theme.fontTitle
                font.bold: true
                Layout.fillWidth: true
            }

            Text {
                text: NetworkService.connectedNetwork ? Math.round(NetworkService.connectedNetwork.signalStrength * 100) + "%" : ""
                color: Theme.textOnAccent
                font.pixelSize: Theme.fontLabel
            }
        }
    }

    SectionSeparator {
        visible: Networking.wifiEnabled && NetworkService.connectedNetwork !== null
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
            spacing: 6

            Repeater {
                model: NetworkService.wifiDev ? NetworkService.wifiDev.networks : []

                delegate: Column {
                    required property var modelData
                    required property int index
                    width: networkColumn.width
                    spacing: 6
                    visible: !modelData.connected

                    Rectangle {
                        id: netItem
                        property bool hovered: false
                        property bool isSelected: NetworkService.selectedNetworkName === modelData.name

                        width: parent.width
                        height: 36
                        radius: 14
                        color: isSelected ? Theme.accent : "transparent"
                        border.width: !isSelected && hovered ? 1 : 0
                        border.color: Theme.controlOutline

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        // Hairline in the middle of the 6 px gap below this row
                        // (and its password form), except after the last row.
                        Rectangle {
                            visible: page.hasLaterListedNetwork(index)
                            x: 0
                            y: netItem.parent.height + 2
                            width: netItem.width
                            height: 1
                            color: Theme.hairline
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: modelData.name
                                color: netItem.isSelected ? Theme.textOnAccent : Theme.text
                                font.pixelSize: Theme.fontTitle
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: modelData.security !== WifiSecurityType.Open && !modelData.known
                                text: "\ud83d\udd12"
                                font.pixelSize: Theme.fontCaption
                            }

                            Text {
                                text: Math.round(modelData.signalStrength * 100) + "%"
                                color: netItem.isSelected ? Theme.textOnAccent : Theme.textDim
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
                                    eapIdentityField.focusInput();
                                } else {
                                    NetworkService.selectedNetworkName = modelData.name;
                                    NetworkService.passwordInput = "";
                                    pskField.focusInput();
                                }
                            }
                        }
                    }

                    // Password input row
                    Item {
                        visible: NetworkService.selectedNetworkName === modelData.name && !modelData.known && modelData.security !== WifiSecurityType.WpaEap && modelData.security !== WifiSecurityType.Wpa2Eap
                        width: parent.width
                        height: visible ? 24 : 0

                        Behavior on height { NumberAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 6

                            InputField {
                                id: pskField
                                Layout.fillWidth: true
                                echoMode: TextInput.Password
                                placeholder: "Password"
                                onTextChanged: NetworkService.passwordInput = text
                                onAccepted: page.connectPsk(modelData)
                            }

                            Rectangle {
                                width: 64
                                height: 24
                                radius: 10
                                color: pskConnectArea.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent

                                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Connect"
                                    color: Theme.textOnAccent
                                    font.pixelSize: Theme.fontLabel
                                    font.bold: true
                                }

                                MouseArea {
                                    id: pskConnectArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.connectPsk(modelData)
                                }
                            }
                        }
                    }

                    // EAP credentials form
                    Item {
                        visible: NetworkService.selectedNetworkName === modelData.name && !modelData.known && (modelData.security === WifiSecurityType.WpaEap || modelData.security === WifiSecurityType.Wpa2Eap)
                        width: parent.width
                        height: visible ? eapColumn.implicitHeight : 0
                        clip: true

                        Behavior on height { NumberAnimation { duration: Theme.animFast } }

                        Column {
                            id: eapColumn
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            spacing: 6

                            // Identity/username field
                            InputField {
                                id: eapIdentityField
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
                                onAccepted: page.connectEap(modelData)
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
                                    color: Theme.accentDanger
                                    font.pixelSize: Theme.fontLabel
                                    Layout.fillWidth: true
                                }

                                Item {
                                    visible: !NetworkService.eapConnecting && NetworkService.eapError === ""
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    width: 64
                                    height: 24
                                    radius: 10
                                    color: eapConnectArea.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent
                                    opacity: NetworkService.eapConnecting ? 0.5 : 1.0

                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Connect"
                                        color: Theme.textOnAccent
                                        font.pixelSize: Theme.fontLabel
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: eapConnectArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: NetworkService.eapConnecting ? Qt.BusyCursor : Qt.PointingHandCursor
                                        onClicked: page.connectEap(modelData)
                                    }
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
