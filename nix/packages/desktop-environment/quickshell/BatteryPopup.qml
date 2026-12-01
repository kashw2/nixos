import Quickshell
import QtQuick
import QtQuick.Layouts
import "."

Variants {
    id: root
    required property var shell
    model: root.shell.popupScreens("battery")

    BasePopup {
        shell: root.shell
        popupName: "battery"

    // Header
    Text {
        text: "Battery"
        color: Theme.text
        font.pixelSize: Theme.fontTitle
        font.bold: true
    }

    // Large percentage
    Text {
        text: BatteryService.percent + "%"
        color: Theme.text
        font.pixelSize: 28
        font.bold: true
        anchors.horizontalCenter: parent.horizontalCenter
    }

    // Status text
    Text {
        text: BatteryService.status
        color: Theme.textDim
        font.pixelSize: Theme.fontBody
        anchors.horizontalCenter: parent.horizontalCenter
    }

    // Charge bar (read-only)
    Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceStrong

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

    // Power draw
    RowLayout {
        visible: BatteryService.powerDraw !== ""
        width: parent.width

        Text {
            text: "Power draw"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }

        Text {
            text: BatteryService.powerDraw
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
        }
    }

    SectionSeparator {}

    // Battery health
    RowLayout {
        width: parent.width

        Text {
            text: "Battery Health"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }

        Text {
            text: BatteryService.healthPercent + "%"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
        }
    }

    SectionSeparator {
        visible: BatteryService.historyCount >= 2
    }

    // History header
    Text {
        visible: BatteryService.historyCount >= 2
        text: "Last Hour"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
    }

    // Charge history sparkline
    HistoryGraph {
        visible: BatteryService.historyCount >= 2
        width: parent.width
        height: 60
        history: BatteryService.history
        maxPoints: 720
        fillArea: false
        lineColor: Theme.textDim
    }
    }
}
