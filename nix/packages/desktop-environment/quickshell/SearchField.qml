// The plain search field shared by the Notifications and Search pages: a
// 32 px row with a drawn magnifier, the query in DejaVu Sans and a faint
// placeholder, sitting directly on the card. No outline, no fill, no
// underline, no count. iconX is the magnifier's x, set by each page to line
// it up with that page's icon column.
//
// Delete rule: a TextInput consumes Delete for forward-delete. With
// captureDelete off (Search) it keeps that behaviour. With captureDelete on
// (Notifications) Delete is reported through deletePressed() so the page can
// dismiss the selected notification; Backspace still edits the query.
// Escape, Up and Down are not consumed here: Up and Down reach the caller's
// Keys handlers, and Escape the pod's, which closes it.
import QtQuick
import "."

Item {
    id: root

    property string placeholder: ""
    property bool captureDelete: false
    property int iconX: 12
    readonly property string text: input.text

    signal accepted()
    signal deletePressed()

    function focusInput() { input.forceActiveFocus(); }
    function clear() { input.text = ""; }

    implicitHeight: 32

    SearchIcon {
        x: root.iconX
        anchors.verticalCenter: parent.verticalCenter
        iconColor: Theme.textDim
    }

    TextInput {
        id: input
        x: 34
        width: root.width - 34 - 16
        height: 32
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        font.pixelSize: Theme.fontBody
        clip: true
        selectionColor: Theme.accent
        selectedTextColor: Theme.textOnAccent

        onAccepted: root.accepted()

        Keys.onDeletePressed: (event) => {
            if (root.captureDelete) root.deletePressed();
            else event.accepted = false;
        }

        cursorDelegate: Rectangle {
            width: 1
            color: Theme.accent
            visible: input.activeFocus
        }

        Text {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            leftPadding: 3
            text: root.placeholder
            color: Theme.iconDim
            font.pixelSize: Theme.fontBody
            visible: input.text === ""
        }
    }
}
