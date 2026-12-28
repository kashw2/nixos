//@ pragma ShellId desktop-shell
// Fixed id so Quickshell.statePath() stays put. Without it the id is a hash
// of the config path, which is a Nix store path that changes on every edit,
// so saved state such as launcher frecency reset on each rebuild.
import Quickshell
import Quickshell.Io
import QtQuick
import "."

// Root of the shell: the island, with the idle inhibitor and night light its
// quick panel toggles, and the popups and windows it opens. Shared state lives
// in singletons: the accent colour, audio, battery, brightness, Bluetooth,
// launcher stats, media, network, notifications, system stats and weather in
// the *Service.qml ones, which popup is open and the quick panel's page in
// Popups.qml, and the animation clock in AnimClock.qml.
ShellRoot {
    id: shell

    // Singletons are only created once something reads them. Start these
    // with the shell, as they do work no window asks for: serving
    // notifications, loading launcher stats before a launch saves over them,
    // and setting Theme.accent.
    readonly property list<QtObject> startedServices: [NotificationService, LauncherService, AccentService]

    property bool nightLight: false

    Process {
        id: nightLightProcess
        command: ["setpriv", "--pdeathsig", "TERM", "hyprsunset", "-t", "4000"]
        running: shell.nightLight
    }

    // Services that should only do work while their quick-panel page is shown.
    Binding { target: AudioService; property: "meterEnabled"; value: Popups.activePopup === "quick" && Popups.quickPage === "volume" }
    Binding { target: BluetoothService; property: "discover"; value: Popups.activePopup === "quick" && Popups.quickPage === "bt" }

    // The island - one capsule per screen
    Island { id: island }

    // Quick-settings panel the capsule opens, with its Wi-Fi, Bluetooth,
    // Sound, Battery, Power, Weather, System monitor, Media, Notifications and
    // Launcher pages (Super+N and Super+M open straight onto the last two) - one
    // per screen, joined to that screen's island, which its focus grab lets
    // through
    QuickPanel { shell: shell; island: island }

    // Battery tooltip - one per screen
    BatteryTooltip {}

    // === Weather Effects Overlay ===
    WeatherOverlay { shell: shell }

    // Polkit authentication agent - password dialog on the focused screen
    AuthDialog {}

    IpcHandler {
        target: "applauncher"

        function show(): void {
            var screen = Popups.focusedScreen();
            if (!(Popups.isOpenOn("quick", screen) && Popups.quickPage === "launcher")) Popups.toggleQuickPage("launcher", screen);
        }

        function hide(): void {
            if (Popups.activePopup === "quick" && Popups.quickPage === "launcher") Popups.closePopup();
        }

        function toggle(): void {
            Popups.toggleQuickPage("launcher", Popups.focusedScreen());
        }
    }

    IpcHandler {
        target: "notifications"

        function show(): void {
            var screen = Popups.focusedScreen();
            if (!(Popups.isOpenOn("quick", screen) && Popups.quickPage === "notifications")) Popups.toggleQuickPage("notifications", screen);
        }

        function hide(): void {
            if (Popups.activePopup === "quick" && Popups.quickPage === "notifications") Popups.closePopup();
        }

        function toggle(): void {
            Popups.toggleQuickPage("notifications", Popups.focusedScreen());
        }
    }
}
