import Quickshell
import QtQuick
import QtQuick.Layouts
import "."

Variants {
    id: root
    required property var shell
    model: root.shell.popupScreens("overflow")

    BasePopup {
        shell: root.shell
        popupName: "overflow"
        popupWidth: 200
        spacing: 4

    Text {
        text: "More"
        color: Theme.text
        font.pixelSize: Theme.fontTitle
        font.bold: true
    }

    Repeater {
        model: [
            { id: "sysMon", label: "System Monitor", visible: true },
            { id: "brightness", label: "Brightness", visible: root.shell.hasBrightness }
        ]

        Rectangle {
            id: row
            required property var modelData
            property bool hovered: false

            visible: modelData.visible
            width: parent.width
            height: 32
            radius: 6
            color: hovered ? Theme.buttonHover : "transparent"

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 8
                spacing: 10

                Item {
                    width: 14
                    height: 14
                    anchors.verticalCenter: parent.verticalCenter

                    SysMonIcon {
                        anchors.centerIn: parent
                        visible: row.modelData.id === "sysMon"
                        cpuHistory: SystemStatsService.cpuHistory
                        ramHistory: SystemStatsService.ramHistory
                        netHistory: SystemStatsService.netTotalHistory
                    }

                    BrightnessIcon {
                        anchors.centerIn: parent
                        visible: row.modelData.id === "brightness"
                        percent: root.shell.brightnessPercent
                    }
                }

                Text {
                    text: row.modelData.label
                    color: Theme.text
                    font.pixelSize: Theme.fontBody
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: row.hovered = true
                onExited: row.hovered = false
                onClicked: root.shell.openPopup(row.modelData.id, root.shell.activePopupScreen)
            }
        }
    }
    }
}
