import Quickshell
import QtQuick
import "."

Variants {
    id: root

    model: Quickshell.screens

    PanelWindow {
        id: batteryTooltipWindow
        required property var modelData
        screen: modelData

        visible: Popups.batteryHovered && Popups.activePopup !== "battery" && BatteryService.timeRemaining !== "" && Popups.batteryHoveredScreen === modelData

        anchors {
            top: true
            left: true
        }
        margins {
            top: 39
            left: Popups.batteryIconX + Popups.batteryIconWidth / 2 - (batteryTooltipText.implicitWidth + 16) / 2
        }
        implicitWidth: batteryTooltipText.implicitWidth + 16
        implicitHeight: batteryTooltipText.implicitHeight + 10
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Theme.surfaceBg

            Text {
                id: batteryTooltipText
                anchors.centerIn: parent
                text: (BatteryService.charging ? "Full in " : "") + BatteryService.timeRemaining + (BatteryService.charging ? "" : " remaining")
                color: Theme.text
                font.pixelSize: Theme.fontLabel
            }
        }
    }
}
