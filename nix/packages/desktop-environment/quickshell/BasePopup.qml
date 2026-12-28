import Quickshell
import Quickshell.Hyprland
import QtQuick
import "."

PanelWindow {
    id: root
    required property string popupName
    required property var modelData

    property int popupWidth: 280
    property int marginTop: 44
    property int cardRadius: 12

    readonly property real screenWidth: modelData ? modelData.width : 0
    property int padding: 12
    property int spacing: 8
    property real maxImplicitHeight: -1
    property color backgroundColor: Theme.surfaceBg
    property color borderColor: Theme.hairline
    property Component backdrop: null

    default property alias contentData: contentColumn.data
    readonly property bool shown: Popups.isOpenOn(popupName, modelData)

    signal cleared()

    screen: modelData
    visible: root.shown || card.opacity > 0.01

    // The popup is created when it opens, so start hidden and reveal on the
    // next tick to keep the open animation. Once fully faded out after
    // closing, tell the shell so it can destroy this instance.
    property bool revealed: false

    Component.onCompleted: Qt.callLater(() => {
        root.revealed = true;
        if (!root.shown) Popups.popupHidden(root.popupName, root.modelData);
    })

    onVisibleChanged: {
        if (visible || root.shown) return;
        // Deferred so this instance isn't destroyed inside its own handler.
        Qt.callLater(() => Popups.popupHidden(root.popupName, root.modelData));
    }

    HyprlandFocusGrab {
        active: root.shown
        windows: [root]
        onCleared: {
            Popups.closePopup();
            root.cleared();
        }
    }

    anchors {
        top: true
        left: true
    }
    margins {
        top: root.marginTop
        // Centred under the island at the top of the screen.
        left: Math.max(8, (root.screenWidth - root.popupWidth) / 2)
    }
    implicitWidth: root.popupWidth
    // One fixed height, as tall as the card may grow, so opening the popup
    // and changing its page never resize the layer-shell window: each resize
    // is a configure, a new buffer and a compositor relayout, and animating
    // the window's height did one per frame. Only the card below animates.
    // Without a maximum, the card may grow to the screen's height less the
    // top margin and a 16 px gap at the bottom.
    implicitHeight: root.maxImplicitHeight > 0 ? root.maxImplicitHeight : root.modelData.height - root.marginTop - 16
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // Only the card takes input. A click on the window's empty space below
    // it goes to the surface underneath, which clears the focus grab and
    // closes the popup, as a click outside a card-sized window did.
    mask: Region { item: card }

    Rectangle {
        id: card
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Math.min(contentColumn.implicitHeight + root.padding * 2, root.implicitHeight)
        radius: root.cardRadius
        color: root.backgroundColor
        border.width: 1
        border.color: root.borderColor
        // The window is taller than the card, so this clip is what keeps
        // the content, and a page sliding out, inside the card while its
        // height animates.
        clip: true

        // Off until the popup has been revealed, so the card opens at its
        // full height instead of growing from its padding as its content is
        // built; on after, so a page switch animates the card.
        Behavior on height {
            enabled: root.revealed && root.shown
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }

        Behavior on border.color { ColorAnimation { duration: 320 } }

        transformOrigin: Item.Top
        opacity: root.shown && root.revealed ? 1 : 0
        scale: root.shown && root.revealed ? 1 : 0.96

        Behavior on opacity { NumberAnimation { duration: Theme.animPopup; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.animPopup; easing.type: Easing.OutCubic } }

        Loader {
            anchors.fill: parent
            z: -1
            active: root.backdrop !== null
            sourceComponent: root.backdrop
        }

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 24
            height: 1
            color: Theme.hairlineTop
        }

        Rectangle {
            id: anchorMark
            y: 0
            width: 28
            height: 2
            radius: 1
            color: Theme.accent
            x: card.width / 2 - width / 2
        }

        Column {
            id: contentColumn
            anchors {
                fill: parent
                margins: root.padding
            }
            spacing: root.spacing
            clip: true
        }
    }
}
