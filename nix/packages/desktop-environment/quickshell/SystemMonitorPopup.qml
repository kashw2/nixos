import Quickshell
import QtQuick
import QtQuick.Layouts
import "."

Variants {
    id: root
    required property var shell
    model: root.shell.popupScreens("sysMon")

    BasePopup {
        shell: root.shell
        popupName: "sysMon"

    Text {
        text: "System Monitor"
        color: Theme.text
        font.pixelSize: Theme.fontTitle
        font.bold: true
    }

    RowLayout {
        width: parent.width
        Text {
            text: "CPU"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }
        Text {
            text: SystemStatsService.cpuPercent + "%"
            color: Theme.text
            font.pixelSize: Theme.fontLabel
            font.bold: true
        }
    }

    Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceStrong

        Rectangle {
            width: parent.width * SystemStatsService.cpuPercent / 100
            height: parent.height
            radius: 3
            color: SystemStatsService.cpuPercent > 90 ? Qt.rgba(0.9, 0.2, 0.2, 0.9)
                 : SystemStatsService.cpuPercent > 70 ? Qt.rgba(0.95, 0.5, 0.15, 0.85)
                 : Qt.rgba(0.4, 0.8, 0.4, 0.7)
            Behavior on width { NumberAnimation { duration: 300 } }
        }
    }

    HistoryGraph {
        visible: SystemStatsService.cpuHistoryCount >= 2
        width: parent.width
        height: 40
        history: SystemStatsService.cpuHistory
        lineColor: Theme.graphCpu
    }

    SectionSeparator {}

    RowLayout {
        width: parent.width
        Text {
            text: "Memory"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }
        Text {
            text: SystemStatsService.ramUsedGb + " / " + SystemStatsService.ramTotalGb + " GB (" + SystemStatsService.ramPercent + "%)"
            color: Theme.text
            font.pixelSize: Theme.fontLabel
            font.bold: true
        }
    }

    Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceStrong

        Rectangle {
            width: parent.width * SystemStatsService.ramPercent / 100
            height: parent.height
            radius: 3
            color: SystemStatsService.ramPercent > 90 ? Qt.rgba(0.9, 0.2, 0.2, 0.9)
                 : SystemStatsService.ramPercent > 70 ? Qt.rgba(0.95, 0.5, 0.15, 0.85)
                 : Qt.rgba(0.3, 0.6, 0.9, 0.7)
            Behavior on width { NumberAnimation { duration: 300 } }
        }
    }

    HistoryGraph {
        visible: SystemStatsService.ramHistoryCount >= 2
        width: parent.width
        height: 40
        history: SystemStatsService.ramHistory
        lineColor: Qt.rgba(0.3, 0.6, 0.9, 0.8)
    }

    SectionSeparator {}

    RowLayout {
        width: parent.width
        Text {
            text: "CPU Temperature"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }
        Text {
            text: SystemStatsService.cpuTemp + "\u00b0C"
            color: SystemStatsService.cpuTemp > 85 ? Qt.rgba(0.9, 0.2, 0.2, 0.9)
                 : SystemStatsService.cpuTemp > 70 ? Qt.rgba(0.95, 0.5, 0.15, 0.85)
                 : Theme.text
            font.pixelSize: Theme.fontLabel
            font.bold: true
        }
    }

    SectionSeparator {}

    RowLayout {
        width: parent.width
        Text {
            text: "Disk (/)"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }
        Text {
            text: SystemStatsService.diskUsed + " / " + SystemStatsService.diskTotal + " (" + SystemStatsService.diskPercent + "%)"
            color: Theme.text
            font.pixelSize: Theme.fontLabel
            font.bold: true
        }
    }

    Rectangle {
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceStrong

        Rectangle {
            width: parent.width * SystemStatsService.diskPercent / 100
            height: parent.height
            radius: 3
            color: SystemStatsService.diskPercent > 90 ? Qt.rgba(0.9, 0.2, 0.2, 0.9)
                 : SystemStatsService.diskPercent > 80 ? Qt.rgba(0.95, 0.5, 0.15, 0.85)
                 : Qt.rgba(0.6, 0.5, 0.8, 0.7)
            Behavior on width { NumberAnimation { duration: 300 } }
        }
    }

    SectionSeparator {}

    RowLayout {
        width: parent.width
        Text {
            text: "Network"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
            Layout.fillWidth: true
        }
    }

    RowLayout {
        width: parent.width
        spacing: 8
        Text {
            text: "\u2193 " + SystemStatsService.formatBytesPerSec(SystemStatsService.netRxRate)
            color: Qt.rgba(0.4, 0.8, 0.4, 1.0)
            font.pixelSize: Theme.fontLabel
            font.bold: true
            Layout.fillWidth: true
        }
        Text {
            text: "\u2191 " + SystemStatsService.formatBytesPerSec(SystemStatsService.netTxRate)
            color: Qt.rgba(0.95, 0.6, 0.3, 1.0)
            font.pixelSize: Theme.fontLabel
            font.bold: true
            horizontalAlignment: Text.AlignRight
        }
    }

    HistoryGraph {
        visible: SystemStatsService.netHistoryCount >= 2
        width: parent.width
        height: 40
        history: SystemStatsService.netRxHistory
        secondaryHistory: SystemStatsService.netTxHistory
        maxValue: SystemStatsService.netRxPeak
        lineColor: Qt.rgba(0.4, 0.8, 0.4, 0.9)
        secondaryColor: Qt.rgba(0.95, 0.6, 0.3, 0.9)
    }
    }
}
