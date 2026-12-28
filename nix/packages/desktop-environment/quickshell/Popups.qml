pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick

// Which popup is open and on which screen: the quick-settings panel, the
// launcher and the notification shade, plus the page the panel shows. Each
// popup is only built while open: its Variants uses popupScreens() as its
// model. One that was just closed or replaced lingers until its fade-out ends
// and it reports back via popupHidden().
Singleton {
    id: root

    // Valid activePopup names: "quick", "applauncher", "notifshade"
    // The open popup and its screen. setPopup() replaces both at once, so
    // nothing ever pairs one popup's name with another's screen.
    property var popupState: ({ name: "", screen: null })
    readonly property string activePopup: popupState.name
    readonly property var activePopupScreen: popupState.screen

    // The page the quick panel shows. Valid quickPage names: "main", "wifi",
    // "bt", "volume", "battery", "power", "weather", "sysMon", "media",
    // "notifications", "launcher"
    property string quickPage: "main"

    property var lingeringPopups: []

    // The island's battery icon, for its hover tooltip.
    property bool batteryHovered: false
    property var batteryHoveredScreen: null
    property real batteryIconX: 0
    property real batteryIconWidth: 0

    function setPopup(name, screen) {
        var old = root.popupState;
        // The popup being replaced lingers. It's added before the switch so
        // it never drops out of its model.
        if (old.name !== "" && old.screen && (old.name !== name || old.screen !== screen)) {
            var kept = root.lingeringPopups.filter(l => l.name !== old.name || l.screen !== old.screen);
            kept.push({ name: old.name, screen: old.screen });
            root.lingeringPopups = kept;
        }
        root.popupState = { name: name, screen: screen };
        // Drop the popup being opened from the lingering list only now, in
        // case it's reopened mid fade-out. Dropping it first would briefly
        // empty its model, so it'd be rebuilt instead of reused.
        if (root.lingeringPopups.some(l => l.name === name && l.screen === screen))
            root.lingeringPopups = root.lingeringPopups.filter(l => l.name !== name || l.screen !== screen);
    }

    // Whether `name` is the popup open on `screen`. Reads popupState rather
    // than activePopup and activePopupScreen, which update one at a time.
    function isOpenOn(name, screen) {
        var state = root.popupState;
        return state.name === name && state.screen === screen;
    }

    function popupScreens(name) {
        var out = [];
        var state = root.popupState;
        if (state.name === name && state.screen) out.push(state.screen);
        for (var i = 0; i < root.lingeringPopups.length; i++) {
            var l = root.lingeringPopups[i];
            if (l.name === name && l.screen && out.indexOf(l.screen) === -1) out.push(l.screen);
        }
        return out;
    }

    function popupHidden(name, screen) {
        root.lingeringPopups = root.lingeringPopups.filter(l => l.name !== name || l.screen !== screen);
    }

    function openPopup(name, screen) {
        root.setPopup(name, screen);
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
    function togglePopup(name, screen) {
        if (root.activePopup === name) root.setPopup("", null);
        else {
            if (name === "quick") root.quickPage = "main";
            root.setPopup(name, screen);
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
        if (root.isOpenOn("quick", screen) && root.quickPage === name) {
            root.setPopup("", null);
            return;
        }
        root.quickPage = name;
        if (!root.isOpenOn("quick", screen)) root.setPopup("quick", screen);
    }

    function closePopup() {
        root.setPopup("", null);
    }
}
