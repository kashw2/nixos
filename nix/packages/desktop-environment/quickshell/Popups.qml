pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick

// Which screen the quick-settings pod is open on, plus the page it shows
// (launcher, notifications and the rest). The pod is only built while
// open: its Variants uses popupScreens() as its model. One that was just
// closed or moved to another screen lingers until its shape has shrunk
// back onto the pill and it reports back via popupHidden().
Singleton {
    id: root

    // The screen the pod is open on; null while closed.
    property var openScreen: null

    // The page the quick panel shows. Valid quickPage names: "main", "wifi",
    // "bt", "volume", "battery", "power", "weather", "sysMon", "media",
    // "notifications", "launcher"
    property string quickPage: "main"

    property var lingeringScreens: []

    // The island's battery icon, for its hover tooltip.
    property bool batteryHovered: false
    property var batteryHoveredScreen: null
    property real batteryIconX: 0
    property real batteryIconWidth: 0

    // Opens the pod on `screen`, or closes it for null.
    function setPopup(screen) {
        var old = root.openScreen;
        // The screen being left lingers. It's added before the switch so
        // its pod never drops out of the model.
        if (old !== null && old !== screen)
            root.lingeringScreens = root.lingeringScreens.filter(s => s !== old).concat([old]);
        root.openScreen = screen;
        // Drop the screen being opened on from the lingering list only now,
        // in case it's reopened mid-close. Dropping it first would briefly
        // empty its model, so it'd be rebuilt instead of reused.
        if (root.lingeringScreens.indexOf(screen) !== -1)
            root.lingeringScreens = root.lingeringScreens.filter(s => s !== screen);
    }

    // Each screen once: inside setPopup() the screen being opened on is
    // briefly both open and lingering.
    function popupScreens() {
        var out = root.openScreen === null ? [] : [root.openScreen];
        return out.concat(root.lingeringScreens.filter(s => s !== root.openScreen));
    }

    function popupHidden(screen) {
        root.lingeringScreens = root.lingeringScreens.filter(s => s !== screen);
    }

    function focusedScreen() {
        var screens = Quickshell.screens;
        var monitor = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.monitor : null;
        if (monitor) {
            for (var i = 0; i < screens.length; i++) {
                if (screens[i].name === monitor.name) return screens[i];
            }
        }
        return screens.length > 0 ? screens[0] : null;
    }

    // Opening the quick panel this way always shows its main page.
    function togglePopup(screen) {
        if (root.openScreen !== null) root.setPopup(null);
        else {
            root.quickPage = "main";
            root.setPopup(screen);
        }
    }

    // Switches the open quick panel to page `name` ("main" for the main page).
    function showQuickPage(name) {
        root.quickPage = name;
    }

    // Closes the quick panel if it is open on `screen` showing page `name`;
    // otherwise opens it on `screen` showing that page. The page is set
    // first, so a panel built by this call starts on it.
    function toggleQuickPage(name, screen) {
        if (root.openScreen === screen && root.quickPage === name) {
            root.setPopup(null);
            return;
        }
        root.quickPage = name;
        if (root.openScreen !== screen) root.setPopup(screen);
    }

    function closePopup() {
        root.setPopup(null);
    }
}
