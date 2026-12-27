import Quickshell
import Quickshell.Hyprland
import QtQuick
import "."

// The quick panel's Power page: lock, suspend, log out, reboot and power
// off. Log out, reboot and power off take a second click to confirm.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 8
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    property string pendingAction: ""

    readonly property var actions: [
        { key: "lock",     label: "Lock",      confirm: false },
        { key: "suspend",  label: "Suspend",   confirm: false },
        { key: "logout",   label: "Log out",   confirm: true },
        { key: "reboot",   label: "Reboot",    confirm: true },
        { key: "poweroff", label: "Power off", confirm: true }
    ]

    function run(key) {
        Popups.closePopup();
        if (key === "lock") {
            Quickshell.execDetached(["loginctl", "lock-session"]);
        } else if (key === "suspend") {
            Quickshell.execDetached(["systemctl", "suspend"]);
        } else if (key === "logout") {
            Hyprland.dispatch("exit");
        } else if (key === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (key === "poweroff") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        }
    }

    PageHeader { title: "Power" }

    Repeater {
        model: page.actions

        Rectangle {
            required property var modelData
            readonly property bool armed: page.pendingAction === modelData.key
            readonly property bool danger: modelData.key === "poweroff" || modelData.key === "reboot"
            property bool hovered: false

            width: parent.width
            height: 40
            radius: 14
            color: armed ? (danger ? Theme.accentDanger : Theme.accent) : "transparent"
            border.width: armed ? 0 : 1
            border.color: hovered ? Theme.controlOutlineHover : Theme.controlOutline

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: parent.modelData.label
                color: parent.armed ? Theme.textOnAccent : Theme.text
                font.pixelSize: Theme.fontTitle
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                visible: parent.armed
                text: "confirm"
                color: Theme.textOnAccent
                font.pixelSize: Theme.fontCaption
                font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: parent.hovered = true
                onExited: parent.hovered = false
                onClicked: {
                    var d = parent.modelData;
                    if (!d.confirm || parent.armed) page.run(d.key);
                    else page.pendingAction = d.key;
                }
            }
        }
    }
}
