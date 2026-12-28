import Quickshell
import QtQuick
import "."

// The quick-settings pod the capsule opens: one card holding the main page
// (QuickMainPage) and the pages it opens in place: Wi-Fi, Bluetooth, Sound,
// Battery, Power, Weather, System monitor, Media, Notifications and Launcher.
// Popups.quickPage is the page to show. The card is the island's capsule
// grown: BasePopup's shape starts on this screen's capsule (pillWidth), grows
// to 440 by the card's height and shrinks back onto it on close, covering
// the capsule the whole time. The Notifications and Launcher pages carry
// their own title row at the shape's top; the others start 16px below it.
Variants {
    id: root

    required property var shell
    // The Island Variants, for this screen's island window.
    required property var island

    model: Popups.popupScreens("quick")

    BasePopup {
        id: popup
        popupName: "quick"
        // The pages' search and password fields need keyboard input.
        focusable: true
        popupWidth: 440
        padding: 16
        spacing: 12
        // The card may reach 26px above the screen's bottom.
        maxImplicitHeight: popup.modelData.height - 26
        // The live width of this screen's island capsule, which the shape
        // starts on and lands back on; never another screen's.
        pillWidth: {
            var list = root.island.instances;
            for (var i = 0; i < list.length; i++) {
                if (list[i].modelData === popup.modelData) return list[i].capsuleWidth;
            }
            return 0;
        }
        // This screen's island, so the focus grab lets its clicks through.
        // Only once the card is revealed: with the island in the grab at the
        // start, Hyprland may give it the keyboard instead of the pod.
        grabWindows: {
            var out = [];
            if (!popup.revealed) return out;
            var list = root.island.instances;
            for (var i = 0; i < list.length; i++) {
                if (list[i].modelData === popup.modelData) out.push(list[i]);
            }
            return out;
        }

        // === Pages ===
        // The main page and one Loader per page. Opening a page slides the
        // main page out to the left and the page in from the right; going
        // back slides the page out to the right and the main page in from
        // the left. A page is loaded while it is shown and while it slides
        // out, then unloads, which stops its work (the Wi-Fi scan). The
        // Notifications and Launcher pages sit at the shape's top (y 0),
        // as each begins with its own 34px title row, hairline and gap; every
        // other page sits 16px down (y 16), where the island's row was. The
        // pager is as tall as the page shown plus that offset, so the card
        // resizes to it.
        Item {
            id: pager

            // The page on show and the page sliding out after a switch, held
            // in one object and replaced in one assignment, so the page
            // being left is never neither shown nor leaving mid-switch,
            // and going back to a page that is still sliding out keeps it
            // loaded instead of rebuilding it.
            property var pageState: ({ shown: "main", leaving: "" })

            width: parent.width
            clip: true
            implicitHeight: {
                if (pager.pageState.shown === "wifi") return 16 + wifiLoader.height;
                if (pager.pageState.shown === "bt") return 16 + bluetoothLoader.height;
                if (pager.pageState.shown === "volume") return 16 + soundLoader.height;
                if (pager.pageState.shown === "battery") return 16 + batteryLoader.height;
                if (pager.pageState.shown === "power") return 16 + powerLoader.height;
                if (pager.pageState.shown === "weather") return 16 + weatherLoader.height;
                if (pager.pageState.shown === "sysMon") return 16 + systemMonitorLoader.height;
                if (pager.pageState.shown === "media") return 16 + mediaLoader.height;
                if (pager.pageState.shown === "notifications") return notificationsLoader.height;
                if (pager.pageState.shown === "launcher") return launcherLoader.height;
                return 16 + mainPage.implicitHeight;
            }

            // A panel built straight onto a page starts on it, with nothing
            // sliding out.
            Component.onCompleted: pager.pageState = { shown: Popups.quickPage, leaving: "" }

            Connections {
                target: Popups
                function onQuickPageChanged() {
                    pager.pageState = { shown: Popups.quickPage, leaving: pager.pageState.shown };
                    leaveTimer.restart();
                }
            }

            // Ends the slide-out, the same 220ms as the slide.
            Timer {
                id: leaveTimer
                interval: 220
                onTriggered: pager.pageState = { shown: pager.pageState.shown, leaving: "" }
            }

            QuickMainPage {
                id: mainPage
                screen: popup.modelData
                shell: root.shell
                x: pager.pageState.shown === "main" ? 0 : -pager.width
                y: 16
                // Hidden behind a page, so its graphs and animated weather
                // icon stop.
                visible: pager.pageState.shown === "main" || pager.pageState.leaving === "main"
                focus: pager.pageState.shown === "main"

                // Off until the panel has been revealed, so a panel opened
                // straight onto a page doesn't slide on its way in.
                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: wifiLoader
                x: pager.pageState.shown === "wifi" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "wifi" || pager.pageState.leaving === "wifi"
                focus: pager.pageState.shown === "wifi"
                sourceComponent: Component {
                    WifiPage { screen: popup.modelData }
                }
                onLoaded: (wifiLoader.item as WifiPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: bluetoothLoader
                x: pager.pageState.shown === "bt" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "bt" || pager.pageState.leaving === "bt"
                focus: pager.pageState.shown === "bt"
                sourceComponent: Component {
                    BluetoothPage { screen: popup.modelData }
                }
                onLoaded: (bluetoothLoader.item as BluetoothPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: soundLoader
                x: pager.pageState.shown === "volume" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "volume" || pager.pageState.leaving === "volume"
                focus: pager.pageState.shown === "volume"
                sourceComponent: Component {
                    SoundPage { screen: popup.modelData }
                }
                onLoaded: (soundLoader.item as SoundPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: batteryLoader
                x: pager.pageState.shown === "battery" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "battery" || pager.pageState.leaving === "battery"
                focus: pager.pageState.shown === "battery"
                sourceComponent: Component {
                    BatteryPage { screen: popup.modelData }
                }
                onLoaded: (batteryLoader.item as BatteryPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: powerLoader
                x: pager.pageState.shown === "power" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "power" || pager.pageState.leaving === "power"
                focus: pager.pageState.shown === "power"
                sourceComponent: Component {
                    PowerPage { screen: popup.modelData }
                }
                onLoaded: (powerLoader.item as PowerPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: weatherLoader
                x: pager.pageState.shown === "weather" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "weather" || pager.pageState.leaving === "weather"
                focus: pager.pageState.shown === "weather"
                sourceComponent: Component {
                    WeatherPage { screen: popup.modelData }
                }
                onLoaded: (weatherLoader.item as WeatherPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: systemMonitorLoader
                x: pager.pageState.shown === "sysMon" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "sysMon" || pager.pageState.leaving === "sysMon"
                focus: pager.pageState.shown === "sysMon"
                sourceComponent: Component {
                    SystemMonitorPage { screen: popup.modelData }
                }
                onLoaded: (systemMonitorLoader.item as SystemMonitorPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: mediaLoader
                x: pager.pageState.shown === "media" ? 0 : pager.width
                y: 16
                width: pager.width
                active: pager.pageState.shown === "media" || pager.pageState.leaving === "media"
                focus: pager.pageState.shown === "media"
                sourceComponent: Component {
                    MediaPage { screen: popup.modelData }
                }
                onLoaded: (mediaLoader.item as MediaPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: notificationsLoader
                x: pager.pageState.shown === "notifications" ? 0 : pager.width
                y: 0
                width: pager.width
                active: pager.pageState.shown === "notifications" || pager.pageState.leaving === "notifications"
                focus: pager.pageState.shown === "notifications"
                sourceComponent: Component {
                    NotificationsPage { screen: popup.modelData }
                }
                onLoaded: (notificationsLoader.item as NotificationsPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }

            Loader {
                id: launcherLoader
                x: pager.pageState.shown === "launcher" ? 0 : pager.width
                y: 0
                width: pager.width
                active: pager.pageState.shown === "launcher" || pager.pageState.leaving === "launcher"
                focus: pager.pageState.shown === "launcher"
                sourceComponent: Component {
                    LauncherPage { screen: popup.modelData }
                }
                onLoaded: (launcherLoader.item as LauncherPage).forceActiveFocus()

                Behavior on x {
                    enabled: popup.revealed
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
