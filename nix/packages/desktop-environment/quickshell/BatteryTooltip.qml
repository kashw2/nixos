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

        visible: Popups.batteryHovered && !(Popups.activePopup === "quick" && Popups.quickPage === "battery") && !Popups.isOpenOn("quick", modelData) && BatteryService.timeRemaining !== "" && Popups.batteryHoveredScreen === modelData

        anchors {
            top: true
            left: true
        }
        margins {
            top: 38
            left: Popups.batteryIconX + Popups.batteryIconWidth / 2 - (batteryTooltipText.implicitWidth + 16) / 2
        }
        implicitWidth: batteryTooltipText.implicitWidth + 16
        implicitHeight: batteryTooltipText.implicitHeight + 10
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Theme.panelBg
            border.width: 1
            border.color: Theme.hairline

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
