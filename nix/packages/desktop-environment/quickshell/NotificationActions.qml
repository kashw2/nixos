import QtQuick
import "."

// Buttons for a live notification's actions. The "default" action gets no
// button: it runs when the notification itself is clicked, through
// invokeDefault().
Flow {
    id: root

    // The live Notification, or null once it has closed.
    property var notification: null
    // Passed to each ActionButton's baseColor and hoverColor.
    property color buttonColor: "transparent"
    property color buttonHoverColor: "transparent"
    // Passed to each ActionButton as textColor, outlineColor and outlineHoverColor.
    property color buttonTextColor: Theme.text
    property color buttonOutlineColor: Theme.controlOutline
    property color buttonOutlineHoverColor: Theme.controlOutlineHover
    // Passed to each ActionButton as height and radius.
    property int buttonHeight: 24
    property int buttonRadius: 10

    // Sent after an action runs. Invoking already dismisses a non-resident
    // notification, so there's nothing left to close.
    signal invoked(string identifier)

    readonly property var actions: {
        var out = [];
        var list = root.notification ? root.notification.actions : [];
        for (var i = 0; i < list.length; i++) out.push(list[i]);
        return out;
    }
    readonly property var defaultAction: root.actions.find(a => a.identifier === "default") || null
    readonly property var buttons: root.actions.filter(a => a.identifier !== "default")

    function invoke(action) {
        // tracked turns false as soon as the notification closes.
        if (!action || !root.notification || !root.notification.tracked) return false;
        var identifier = action.identifier;
        action.invoke();
        root.invoked(identifier);
        return true;
    }

    function invokeDefault() {
        return root.invoke(root.defaultAction);
    }

    visible: root.buttons.length > 0
    spacing: 6

    Repeater {
        model: root.buttons

        ActionButton {
            required property var modelData

            TextMetrics {
                id: metrics
                font.pixelSize: Theme.fontLabel
                text: modelData ? modelData.text : ""
                elide: Text.ElideRight
                elideWidth: root.width - 16
            }

            width: Math.max(56, Math.min(root.width, metrics.advanceWidth + 16))
            label: metrics.elidedText
            height: root.buttonHeight
            radius: root.buttonRadius
            baseColor: root.buttonColor
            hoverColor: root.buttonHoverColor
            textColor: root.buttonTextColor
            outlineColor: root.buttonOutlineColor
            outlineHoverColor: root.buttonOutlineHoverColor
            onClicked: root.invoke(modelData)
        }
    }
}
