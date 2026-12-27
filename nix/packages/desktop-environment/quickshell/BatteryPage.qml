import QtQuick
import QtQuick.Layouts
import "."

// The quick panel's Battery page: charge, status, power draw, health and
// the last hour's charge.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 12
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    PageHeader { title: "Battery" }

    // Charge section: large percentage, status and the read-only charge bar
    Rectangle {
        width: parent.width
        height: chargeColumn.implicitHeight + 24
        radius: 14
        color: "transparent"

        Column {
            id: chargeColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 8

            Text {
                text: BatteryService.percent + "%"
                color: Theme.text
                font.pixelSize: 28
                font.bold: true
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Text {
                text: BatteryService.status
                color: Theme.textDim
                font.pixelSize: Theme.fontBody
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Rectangle {
                width: parent.width
                height: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.12)

                Rectangle {
                    width: parent.width * BatteryService.percent / 100
                    height: parent.height
                    radius: 3
                    color: {
                        if (BatteryService.charging) return Qt.rgba(0.4, 0.8, 0.4, 0.7);
                        if (BatteryService.percent <= 10) return Qt.rgba(0.9, 0.2, 0.2, 0.9);
                        if (BatteryService.percent <= 25) return Qt.rgba(0.95, 0.5, 0.15, 0.85);
                        if (BatteryService.percent <= 50) return Qt.rgba(0.95, 0.85, 0.2, 0.8);
                        return Qt.rgba(0.4, 0.8, 0.4, 0.7);
                    }

                    Behavior on width { NumberAnimation { duration: 300 } }
                }
            }
        }
    }

    SectionSeparator { }

    // Power draw section
    Rectangle {
        visible: BatteryService.powerDraw !== ""
        width: parent.width
        height: 40
        radius: 14
        color: "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12

            Text {
                text: "Power draw"
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
                Layout.fillWidth: true
            }

            Text {
                text: BatteryService.powerDraw
                color: Theme.text
                font.pixelSize: Theme.fontLabel
            }
        }
    }

    SectionSeparator { visible: BatteryService.powerDraw !== "" }

    // Battery health section
    Rectangle {
        width: parent.width
        height: 40
        radius: 14
        color: "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12

            Text {
                text: "Battery Health"
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
                Layout.fillWidth: true
            }

            Text {
                text: BatteryService.healthPercent + "%"
                color: Theme.text
                font.pixelSize: Theme.fontLabel
            }
        }
    }

    SectionSeparator { visible: BatteryService.historyCount >= 2 }

    // Charge history section
    Rectangle {
        visible: BatteryService.historyCount >= 2
        width: parent.width
        height: 12 + historyTitle.implicitHeight + 8 + 60 + 12
        radius: 14
        color: "transparent"

        Text {
            id: historyTitle
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 12
            anchors.topMargin: 12
            text: "Last Hour"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
        }

        HistoryGraph {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.bottomMargin: 12
            height: 60
            history: BatteryService.history
            maxPoints: 720
            fillArea: false
            lineColor: Theme.textDim
        }
    }
}
