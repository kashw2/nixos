// The round search field shared by the Notifications and Search pages: a
// 32 px outlined pill with a drawn magnifier, the query in DejaVu Sans and a
// faint placeholder. No fill, no underline, no count.
//
// Delete rule: a TextInput consumes Delete for forward-delete. With
// captureDelete off (Search) it keeps that behaviour. With captureDelete on
// (Notifications) Delete is reported through deletePressed() so the page can
// dismiss the selected notification; Backspace still edits the query.
// Escape, Up and Down are not consumed here and reach the caller's Keys
// handlers.
import QtQuick
import "."

Item {
    id: root

    property string placeholder: ""
    property bool captureDelete: false
    readonly property string text: input.text

    signal accepted()
    signal deletePressed()

    function focusInput() { input.forceActiveFocus(); }
    function clear() { input.text = ""; }

    implicitHeight: 32

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: "transparent"
        border.width: 1
        border.color: Theme.controlOutline
    }

    SearchIcon {
        x: 12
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
