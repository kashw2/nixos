import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "."

// The quick panel's Bluetooth page: the on/off toggle and the connected,
// paired and discovered devices.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 8
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    PageHeader {
        title: "Bluetooth"

        ToggleSwitch {
            active: BluetoothService.powered
            onClicked: BluetoothService.toggle()
        }
    }

    SectionSeparator {}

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

            visible: isConnected
            width: parent.width
            height: 36
            radius: 14
            color: connectedHover.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: modelData.name
                    color: Theme.textOnAccent
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    readonly property var level: modelData.batteryAvailable ? Math.round(modelData.battery * 100) : undefined
                    text: level !== undefined ? level + "%" : "Connected"
                    color: Theme.textOnAccent
                    font.pixelSize: Theme.fontLabel
                    font.bold: level !== undefined && level <= 20
                }
            }

            MouseArea {
                id: connectedHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: BluetoothService.disconnectDevice(modelData)
            }
        }
    }

    SectionSeparator {
        visible: BluetoothService.powered && BluetoothService.connected.length > 0
    }

    // Paired devices header
    Text {
        text: "Paired"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        font.bold: true
        visible: BluetoothService.powered && BluetoothService.paired.length > 0
    }

    // True when a paired device after this index is still listed (connected
    // devices are shown above, not in this list).
    function hasLaterPairedDevice(index) {
        var paired = BluetoothService.paired;
        for (var i = index + 1; i < paired.length; i++) {
            if (!paired[i].connected) return true;
        }
        return false;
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
            spacing: 6

            Repeater {
                model: BluetoothService.paired

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    property bool isConnected: modelData.connected
                    property bool hovered: false

                    visible: !isConnected
                    width: btDeviceColumn.width
                    height: 36
                    radius: 14
                    color: "transparent"
                    border.width: hovered ? 1 : 0
                    border.color: Theme.controlOutline

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    // Hairline in the middle of the 6 px gap below this row.
                    Rectangle {
                        visible: page.hasLaterPairedDevice(index)
                        x: 0
                        y: parent.height + 2
                        width: parent.width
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
                            color: Theme.text
                            font.pixelSize: Theme.fontTitle
                            elide: Text.ElideRight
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
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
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
            spacing: 6

            Repeater {
                model: BluetoothService.discovered

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    property bool hovered: false

                    width: btAvailableColumn.width
                    height: 36
                    radius: 14
                    color: "transparent"
                    border.width: hovered ? 1 : 0
                    border.color: Theme.controlOutline

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    // Hairline in the middle of the 6 px gap below this row.
                    Rectangle {
                        visible: index < BluetoothService.discovered.length - 1
                        x: 0
                        y: parent.height + 2
                        width: parent.width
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
                color: Theme.textDim
                font.pixelSize: Theme.fontBody
                font.italic: true
                leftPadding: 12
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
