import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "."

// The pod's frame: a fixed-size layer-shell window at the very top of the
// screen, over this screen's island, holding one solid-black shape. The shape
// starts exactly on the island's capsule (pillWidth wide, 34 tall, square top,
// bottom radius 14, centred on a whole pixel) and grows in one 280ms OutCubic
// movement to the card (popupWidth wide, cardHeight tall, bottom radius 24).
// Closing runs the same movement back onto the capsule's live width, and the
// window unmaps once it lands. Width, height and both radii are written out
// from the one progress, grow, so the shape is exactly the pill at 0 and
// exactly the card at 1.
//
// While the shape is under 48 tall (the 34px title row plus the 14px the
// content clip keeps off the corners) it leaves the middle of its top 34px
// unpainted, over the capsule's straight part, and the content clip is shut.
// The island's own black capsule fills that gap with its row, so the open's
// first frames and the close's last ones are one black shape showing the
// pill's own row, and the pod's title row only appears once it fits whole.
//
// The content is built at its final size and place from the first frame and
// the growing edge uncovers it. Nothing fades: a half-transparent card would
// show the island through it. A plain rectangle clips the content to the
// shape less its bottom 14px, the smallest corner, so it can't show past the
// rounded corners (at most a pixel or two at the very edge mid-morph, none at
// rest). A ClippingRectangle would draw all pod text in an offscreen layer.
//
// Only the shape takes input while the pod is shown. While it shrinks the
// input region is empty, so clicks reach the island and the apps under it.
// The window never changes size; only the items inside it animate.
PanelWindow {
    id: root
    required property string popupName
    required property var modelData

    property int popupWidth: 280

    readonly property real screenWidth: modelData ? modelData.width : 0
    property int padding: 12
    property int spacing: 8
    property real maxImplicitHeight: -1
    // The live width of this screen's island capsule: the shape starts on it
    // and lands back on it.
    property real pillWidth: 0
    // Windows the focus grab also lets through: this screen's island, under
    // the shape, so a click that reaches it doesn't clear the grab first.
    property var grabWindows: []

    default property alias contentData: contentColumn.data
    readonly property bool shown: Popups.isOpenOn(popupName, modelData)

    signal cleared()

    screen: modelData
    // Mapped while open and while the shape shrinks back onto the pill.
    visible: root.shown || root.grow > 0
    // Not "quickshell", so the blur layer rule can't match the opaque shape,
    // and Hyprland's "pod-no-anim" rule keeps a compositor fade off it.
    WlrLayershell.namespace: "pod"

    // The popup is created when it opens, so start hidden and reveal on the
    // next tick to keep the open animation. Once the shape has shrunk back
    // onto the pill after closing, tell the shell so it can destroy this
    // instance.
    property bool revealed: false

    // The morph's progress: 0 is the pill, 1 is the card. One Behavior, the
    // same curve both ways; a reopen mid-close grows from where it is.
    property real grow: root.shown && root.revealed ? 1 : 0
    Behavior on grow { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

    // The card's height: the content and 16px below it, at most the window.
    // Animated whenever the shape is off the pill, so the pod opens on its
    // full height, and a page switch, a list change or a notification
    // arriving mid-close resizes it instead of jumping.
    property real cardHeight: Math.min(contentColumn.implicitHeight + root.padding, root.implicitHeight)
    Behavior on cardHeight {
        enabled: root.grow > 0
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    Component.onCompleted: Qt.callLater(() => {
        root.revealed = true;
        if (!root.shown) Popups.popupHidden(root.popupName, root.modelData);
    })

    // The pod's focus grab lists the island only once the shape is revealed.
    // Closing drops the flag at once, so a quick reopen on this same window
    // starts pod-only again and reveals on the next tick, as a new window does.
    onShownChanged: {
        if (!root.shown) {
            root.revealed = false;
            return;
        }
        Qt.callLater(() => {
            if (root.shown) root.revealed = true;
        });
    }

    onVisibleChanged: {
        if (visible || root.shown) return;
        // Deferred so this instance isn't destroyed inside its own handler.
        Qt.callLater(() => Popups.popupHidden(root.popupName, root.modelData));
    }

    HyprlandFocusGrab {
        active: root.shown
        windows: [root].concat(root.grabWindows)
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
        // At the screen's top edge, over the island (exclusion ignored).
        top: 0
        // Centred on the screen, as the island is.
        left: Math.max(8, (root.screenWidth - root.popupWidth) / 2)
    }
    implicitWidth: root.popupWidth
    // One fixed height, as tall as the card may grow, so opening the popup
    // and changing its page never resize the layer-shell window: each resize
    // is a configure, a new buffer and a compositor relayout, and animating
    // the window's height did one per frame. Only the shape animates.
    // Without a maximum, the card may grow to the screen's height less a
    // 16 px gap at the bottom.
    implicitHeight: root.maxImplicitHeight > 0 ? root.maxImplicitHeight : root.modelData.height - 16
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // Only the shape takes input while shown: a click on the window's empty
    // space goes to the surface underneath, which clears the focus grab and
    // closes the popup. Empty while closing, so the shrinking shape lets
    // clicks through to the island (a click on it regrows the pod) and apps.
    mask: Region { item: root.shown ? podShape : null }

    // The one black shape, linear in grow from the pill to the card.
    Rectangle {
        id: podShape
        x: Math.round((root.popupWidth - podShape.width) / 2)
        y: 0
        width: root.pillWidth + (root.popupWidth - root.pillWidth) * root.grow
        height: 34 + (root.cardHeight - 34) * root.grow
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: 14 + 10 * root.grow
        bottomRightRadius: 14 + 10 * root.grow
        // Under 48 tall the three pieces below paint the shape instead.
        color: podShape.height < 48 ? "transparent" : Theme.islandBg

        // Under 48 tall: the shape less the middle of its top 34px, which
        // sits over the capsule's straight part (14px in from each side, with
        // the capsule's own whole-pixel x), so the island's black capsule
        // fills the gap with its row and meets the pieces with no seam. Each
        // piece is a clipped copy of the whole shape, as Qt caps each corner
        // radius at half an item's smaller side.
        Item {
            visible: podShape.height < 48
            width: podShape.width
            height: podShape.height

            // Below the capsule: the shape's bottom, full width.
            Item {
                y: 34
                width: podShape.width
                height: podShape.height - 34
                clip: true

                Rectangle {
                    y: -34
                    width: podShape.width
                    height: podShape.height
                    bottomLeftRadius: 14 + 10 * root.grow
                    bottomRightRadius: 14 + 10 * root.grow
                    color: Theme.islandBg
                }
            }

            // Left of the island's row: the shape's edge to 14px inside the
            // capsule.
            Item {
                width: Math.round((root.popupWidth - root.pillWidth) / 2) + 14 - podShape.x
                height: 34
                clip: true

                Rectangle {
                    width: podShape.width
                    height: podShape.height
                    bottomLeftRadius: 14 + 10 * root.grow
                    bottomRightRadius: 14 + 10 * root.grow
                    color: Theme.islandBg
                }
            }

            // Right of the island's row: 14px inside the capsule to the
            // shape's edge.
            Item {
                id: podRightOfRow
                x: Math.round((root.popupWidth - root.pillWidth) / 2) + root.pillWidth - 14 - podShape.x
                width: podShape.width - podRightOfRow.x
                height: 34
                clip: true

                Rectangle {
                    x: -podRightOfRow.x
                    width: podShape.width
                    height: podShape.height
                    bottomLeftRadius: 14 + 10 * root.grow
                    bottomRightRadius: 14 + 10 * root.grow
                    color: Theme.islandBg
                }
            }
        }

        // The shape's top 34px, where the island's capsule was: a click here
        // that no control takes closes the pod, as a click on the island did.
        // Below the content, so its controls get their own clicks.
        MouseArea {
            width: podShape.width
            height: 34
            cursorShape: Qt.PointingHandCursor
            onClicked: Popups.closePopup()
        }

        // The content's clip: the shape less its bottom 14px, the smallest
        // corner, so the content can't show past the rounded corners. The
        // window is taller than the shape, so this clip is also what keeps
        // the content inside the shape while it grows, shrinks or resizes.
        // Shut while the shape is under 48 tall, where the island's row shows
        // instead; it opens on the full 34px. Shut, not hidden, so keyboard
        // focus stays in the page.
        Item {
            width: podShape.width
            height: podShape.height < 48 ? 0 : podShape.height - 14
            clip: true

            // At its final place from the first frame (window x padding), so
            // the shape's growing edge uncovers it where it stays.
            Column {
                id: contentColumn
                x: root.padding - podShape.x
                y: 0
                width: root.popupWidth - root.padding * 2
                spacing: root.spacing
            }
        }
    }
}
