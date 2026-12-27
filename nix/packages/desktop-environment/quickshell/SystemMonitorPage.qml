import QtQuick
import "."

// The quick panel's System monitor page: an instrument list of CPU, memory,
// temperature, disk and network. Each row is a glyph, a name with its detail,
// a small trend and the current value, with hairlines between rows.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 0
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    PageHeader { title: "System monitor" }

    Item {
        width: 1
        height: 8
    }

    Item {
        width: parent.width
        height: 60

        Text {
            x: 0
            width: 32
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: "\uf4bc"
            color: Theme.textDim
            font.family: "JetBrainsMono Nerd Font Propo"
            font.pixelSize: 16
        }

        Column {
            x: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: "CPU"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
            Text {
                text: "peak " + Math.round(Math.max.apply(null, SystemStatsService.cpuHistory.concat([SystemStatsService.cpuPercent]))) + "% · 5 min"
                color: Theme.textDim
                font.pixelSize: Theme.fontCaption
            }
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(SystemStatsService.cpuPercent) + "%"
            color: Theme.text
            font.pixelSize: 20
            font.bold: true
        }
        HistoryGraph {
            x: parent.width - 80 - width
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            height: 28
            visible: SystemStatsService.cpuHistoryCount >= 2
            history: SystemStatsService.cpuHistory
            minValue: 0
            maxValue: 100
            showGrid: false
            fillArea: false
            lineWidth: 1.5
            lineColor: Theme.accent
            maxPoints: 60
        }
    }

    SectionSeparator { }

    Item {
        width: parent.width
        height: 60

        Text {
            x: 0
            width: 32
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: "\uefc5"
            color: Theme.textDim
            font.family: "JetBrainsMono Nerd Font Propo"
            font.pixelSize: 16
        }

        Column {
            x: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: "Memory"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
            Text {
                text: SystemStatsService.ramUsedGb.toFixed(1) + " / " + SystemStatsService.ramTotalGb.toFixed(1) + " GB"
                color: Theme.textDim
                font.pixelSize: Theme.fontCaption
            }
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(SystemStatsService.ramPercent) + "%"
            color: Theme.text
            font.pixelSize: 20
            font.bold: true
        }
        HistoryGraph {
            x: parent.width - 80 - width
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            height: 28
            visible: SystemStatsService.ramHistoryCount >= 2
            history: SystemStatsService.ramHistory
            minValue: 0
            maxValue: 100
            showGrid: false
            fillArea: false
            lineWidth: 1.5
            lineColor: Theme.accent
            maxPoints: 60
        }
    }

    SectionSeparator { }

    Item {
        width: parent.width
        height: 60

        Text {
            x: 0
            width: 32
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: "\u{f050f}"
            color: Theme.textDim
            font.family: "JetBrainsMono Nerd Font Propo"
            font.pixelSize: 16
        }

        Column {
            x: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: "Temperature"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
            Text {
                text: SystemStatsService.cpuTemp === 0 ? "no sensor" : "max " + Math.max.apply(null, SystemStatsService.tempHistory.concat([SystemStatsService.cpuTemp])) + "°C · 5 min"
                color: Theme.textDim
                font.pixelSize: Theme.fontCaption
            }
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: SystemStatsService.cpuTemp === 0 ? "—" : SystemStatsService.cpuTemp + "°"
            color: SystemStatsService.cpuTemp >= 90 ? Theme.accentDanger
                 : SystemStatsService.cpuTemp >= 80 ? "#e0a040"
                 : Theme.text
            font.pixelSize: 20
            font.bold: true
        }
        HistoryGraph {
            x: parent.width - 80 - width
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            height: 28
            visible: SystemStatsService.cpuTemp > 0 && SystemStatsService.tempHistoryCount >= 2
            history: SystemStatsService.tempHistory
            minValue: 30
            maxValue: 100
            showGrid: false
            fillArea: false
            lineWidth: 1.5
            lineColor: Theme.accent
            maxPoints: 60
        }
    }

    SectionSeparator { }

    Item {
        width: parent.width
        height: 60

        Text {
            x: 0
            width: 32
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: "\u{f02ca}"
            color: Theme.textDim
            font.family: "JetBrainsMono Nerd Font Propo"
            font.pixelSize: 16
        }

        Column {
            x: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: "Disk /"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
            Text {
                text: SystemStatsService.diskUsed + " / " + SystemStatsService.diskTotal
                color: Theme.textDim
                font.pixelSize: Theme.fontCaption
            }
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: SystemStatsService.diskPercent + "%"
            color: Theme.text
            font.pixelSize: 20
            font.bold: true
        }
        Rectangle {
            x: parent.width - 80 - width
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            height: 6
            radius: 3
            color: Qt.rgba(1, 1, 1, 0.12)

            Rectangle {
                width: parent.width * SystemStatsService.diskPercent / 100
                height: parent.height
                radius: 3
                color: Theme.accent
            }
        }
    }

    SectionSeparator { }

    Item {
        width: parent.width
        height: 60

        Text {
            x: 0
            width: 32
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: "\u{f04e1}"
            color: Theme.textDim
            font.family: "JetBrainsMono Nerd Font Propo"
            font.pixelSize: 16
        }

        Column {
            x: 44
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                text: "Network"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
            Text {
                text: "↑ " + SystemStatsService.formatBytesPerSec(SystemStatsService.netTxRate)
                color: Theme.textDim
                font.pixelSize: Theme.fontCaption
            }
        }

        Column {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                anchors.right: parent.right
                text: SystemStatsService.formatBytesPerSec(SystemStatsService.netRxRate).split(" ")[0]
                color: Theme.text
                font.pixelSize: 20
                font.bold: true
            }
            Text {
                anchors.right: parent.right
                text: SystemStatsService.formatBytesPerSec(SystemStatsService.netRxRate).split(" ")[1] + " ↓"
                color: Theme.textDim
                font.pixelSize: 10
            }
        }
        HistoryGraph {
            x: parent.width - 80 - width
            anchors.verticalCenter: parent.verticalCenter
            width: 96
            height: 28
            visible: SystemStatsService.netHistoryCount >= 2
            history: SystemStatsService.netRxHistory
            secondaryHistory: SystemStatsService.netTxHistory
            secondaryColor: Qt.rgba(1, 1, 1, 0.6)
            maxValue: Math.max(1, Math.max.apply(null, SystemStatsService.netRxHistory), Math.max.apply(null, SystemStatsService.netTxHistory))
            showGrid: false
            fillArea: false
            lineWidth: 1.5
            lineColor: Theme.accent
            maxPoints: 60
        }
    }
}
