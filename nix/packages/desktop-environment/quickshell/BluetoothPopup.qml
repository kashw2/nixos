import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "."

Variants {
    id: root
    required property var shell
    model: root.shell.popupScreens("bt")

    BasePopup {
        shell: root.shell
        popupName: "bt"

    HeaderWithToggle {
        title: "Bluetooth"
        active: BluetoothService.powered
        onToggled: BluetoothService.toggle()
    }

    SectionSeparator { color: Theme.surfaceSubtle }

    // Connected devices header
    Text {
        text: "Connected"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        font.bold: true
        visible: BluetoothService.powered && BluetoothService.connected.length > 0
    }

    // Connected devices list
    Repeater {
        model: BluetoothService.powered ? BluetoothService.paired : []

        delegate: Rectangle {
            required property var modelData
            property bool isConnected: modelData.connected
            property bool hovered: false

            visible: isConnected
            width: parent.width
            height: 36
            radius: 6
            color: hovered ? Theme.surfaceActive : Theme.surfaceBg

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
                    font.bold: true
                    Layout.fillWidth: true
                }

                Text {
                    readonly property var level: modelData.batteryAvailable ? Math.round(modelData.battery * 100) : undefined
                    text: level !== undefined ? level + "%" : "Connected"
                    color: level !== undefined && level <= 20 ? Theme.accentDanger : Theme.textDim
                    font.pixelSize: Theme.fontLabel
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: parent.hovered = true
                onExited: parent.hovered = false
                onClicked: BluetoothService.disconnectDevice(modelData)
            }
        }
    }

    SectionSeparator {
        visible: BluetoothService.powered && BluetoothService.connected.length > 0
        color: Theme.surfaceSubtle
    }

    // Paired devices header
    Text {
        text: "Paired"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        font.bold: true
        visible: BluetoothService.powered && BluetoothService.paired.length > 0
    }

    // Paired devices list
    Flickable {
        ScrollBar.vertical: ThinScrollBar {}
        visible: BluetoothService.powered
        width: parent.width
        height: Math.min(contentHeight, 250)
        contentHeight: btDeviceColumn.implicitHeight
        clip: true

        Column {
            id: btDeviceColumn
            width: parent.width
            spacing: 2

            Repeater {
                model: BluetoothService.paired

                delegate: Rectangle {
                    required property var modelData
                    property bool isConnected: modelData.connected
                    property bool hovered: false

                    visible: !isConnected
                    width: btDeviceColumn.width
                    height: 36
                    radius: 6
                    color: hovered ? Theme.buttonHover : "transparent"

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
                            text: "Paired"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontLabel
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: parent.hovered = true
                        onExited: parent.hovered = false
                        onClicked: BluetoothService.connectDevice(modelData)
                    }
                }
            }
        }
    }

    SectionSeparator {
        visible: BluetoothService.powered && BluetoothService.discovered.length > 0
        color: Theme.surfaceSubtle
    }

    // Available devices header
    RowLayout {
        width: parent.width
        visible: BluetoothService.powered
        spacing: 6

        Text {
            text: "Available"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            text: BluetoothService.scanning ? "Scanning…" : ""
            color: Theme.iconDim
            font.pixelSize: Theme.fontCaption
            font.italic: true
        }
    }

    // Available (discovered, unpaired) devices list
    Flickable {
        ScrollBar.vertical: ThinScrollBar {}
        visible: BluetoothService.powered
        width: parent.width
        height: Math.min(contentHeight, 180)
        contentHeight: btAvailableColumn.implicitHeight
        clip: true

        Column {
            id: btAvailableColumn
            width: parent.width
            spacing: 2

            Repeater {
                model: BluetoothService.discovered

                delegate: Rectangle {
                    required property var modelData
                    property bool hovered: false

                    width: btAvailableColumn.width
                    height: 36
                    radius: 6
                    color: hovered ? Theme.buttonHover : "transparent"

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
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Pair"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontLabel
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: parent.hovered = true
                        onExited: parent.hovered = false
                        onClicked: BluetoothService.pairDevice(modelData)
                    }
                }
            }

            Text {
                visible: BluetoothService.discovered.length === 0
                text: BluetoothService.scanning ? "Searching for devices…" : "No devices found"
                color: Theme.iconDim
                font.pixelSize: Theme.fontBody
                font.italic: true
                leftPadding: 10
            }
        }
    }

    // Bluetooth off message
    Text {
        visible: !BluetoothService.powered
        text: "Bluetooth is disabled"
        color: Theme.textDim
        font.pixelSize: Theme.fontBody
    }
    }
}
