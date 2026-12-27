import QtQuick
import QtQuick.Layouts
import "."

// The quick panel's System monitor page: CPU, memory, temperature, disk
// and network, each in its own tile with its recent history.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 8
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    PageHeader { title: "System monitor" }

    Rectangle {
        width: parent.width
        height: cpuColumn.implicitHeight + 24
        radius: 14
        color: Theme.panelTile

        Column {
            id: cpuColumn
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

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
                color: Qt.rgba(1, 1, 1, 0.12)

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
        }
    }

    Rectangle {
        width: parent.width
        height: ramColumn.implicitHeight + 24
        radius: 14
        color: Theme.panelTile

        Column {
            id: ramColumn
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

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
                color: Qt.rgba(1, 1, 1, 0.12)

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
                lineColor: Theme.graphRam
            }
        }
    }

    Rectangle {
        width: parent.width
        height: tempRow.implicitHeight + 24
        radius: 14
        color: Theme.panelTile

        RowLayout {
            id: tempRow
            x: 12
            y: 12
            width: parent.width - 24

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
    }

    Rectangle {
        width: parent.width
        height: diskColumn.implicitHeight + 24
        radius: 14
        color: Theme.panelTile

        Column {
            id: diskColumn
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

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
                color: Qt.rgba(1, 1, 1, 0.12)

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
        }
    }

    Rectangle {
        width: parent.width
        height: netColumn.implicitHeight + 24
        radius: 14
        color: Theme.panelTile

        Column {
            id: netColumn
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 8

            Text {
                text: "Network"
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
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
}
