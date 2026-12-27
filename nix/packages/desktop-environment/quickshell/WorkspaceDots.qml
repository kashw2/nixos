import Quickshell.Hyprland
import QtQuick
import "."

// The capsule's workspace dots, sorted by number with special workspaces
// hidden. The focused workspace is an accent pill, an urgent one a red dot,
// one with windows a filled dot and an empty one a ring. Clicking a dot
// focuses its workspace; scrolling over them moves to the next or previous.
// The items touch and are as tall as the capsule, so no scroll over the
// strip falls through to the capsule's volume wheel.
Row {
    spacing: 0

    Repeater {
        model: {
            var ws = Hyprland.workspaces.values.slice();
            ws.sort(function (a, b) {
                var an = parseInt(a.name, 10);
                var bn = parseInt(b.name, 10);
                if (isNaN(an) && isNaN(bn)) return a.name < b.name ? -1 : 1;
                if (isNaN(an)) return 1;
                if (isNaN(bn)) return -1;
                return an - bn;
            });
            return ws;
        }

        Item {
            id: wsItem
            required property var modelData
            property string wsName: modelData && modelData.name ? modelData.name : ""
            property bool isActive: modelData !== null && Hyprland.focusedWorkspace === modelData
            readonly property bool urgent: modelData && modelData.urgent === true && !isActive
            readonly property bool hasWindows: modelData !== null && modelData.toplevels.values.length > 0

            visible: wsName !== "" && !wsName.startsWith("special")
            width: isActive ? 26 : 14
            height: 34

            Rectangle {
                anchors.centerIn: parent
                width: wsItem.isActive ? 18 : 6
                height: 6
                radius: 3
                color: wsItem.isActive ? Theme.accent
                     : wsItem.urgent ? Theme.accentDanger
                     : wsItem.hasWindows ? Theme.textDim
                     : "transparent"
                border.width: wsItem.isActive || wsItem.urgent || wsItem.hasWindows ? 0 : 1
                border.color: Theme.textDim
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Popups.closePopup();
                    wsItem.modelData.activate();
                }
                onWheel: event => {
                    Popups.closePopup();
                    Hyprland.dispatch(event.angleDelta.y > 0
                        ? 'hl.dsp.focus({ workspace = "e-1" })'
                        : 'hl.dsp.focus({ workspace = "e+1" })');
                }
            }
        }
    }
}
