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
// the *Service.qml ones, which popup is open in Popups.qml, and the animation
// clock in AnimClock.qml.
ShellRoot {
    id: shell

    // Singletons are only created once something reads them. Start these
    // with the shell, as they do work no window asks for: serving
    // notifications, loading launcher stats before a launch saves over them,
    // and setting Theme.accent.
    readonly property list<QtObject> startedServices: [NotificationService, LauncherService, AccentService]

    property bool idleInhibited: false
    property bool nightLight: false

    Process {
        id: idleInhibitor
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=quickshell",
            "--why=Manually inhibited from the quick panel", "--mode=block",
            "cat"]
        stdinEnabled: true
        running: shell.idleInhibited
    }

    Process {
        id: nightLightProcess
        command: ["setpriv", "--pdeathsig", "TERM", "hyprsunset", "-t", "4000"]
        running: shell.nightLight
    }

    // Services that should only do work while their popup is open.
    Binding { target: AudioService; property: "meterEnabled"; value: Popups.activePopup === "volume" }
    Binding { target: BluetoothService; property: "discover"; value: Popups.activePopup === "bt" }

    // The island - one capsule per screen
    Island {}

    // Quick-settings panel the capsule opens - one per screen
    QuickPanel { shell: shell }

    // WiFi popup - one per screen
    WifiPopup {}

    // Bluetooth popup - one per screen
    BluetoothPopup {}

    // Volume popup - one per screen
    VolumePopup {}

    // Battery tooltip - one per screen
    BatteryTooltip {}

    // Battery popup - one per screen
    BatteryPopup {}

    // System monitor popup - one per screen
    SystemMonitorPopup {}

    // Power menu popup - one per screen
    PowerPopup {}

    // Weather forecast popup - one per screen
    WeatherPopup {}

    // Media player popup - one per screen
    MediaPlayerPopup {}

    // === Weather Effects Overlay ===
    WeatherOverlay { shell: shell }

    // App launcher - one per screen, surfaced via IPC from Hyprland
    AppLauncher {}

    // Notification shade - one per screen, surfaced via IPC from Hyprland
    NotificationShade {}

    // Polkit authentication agent - password dialog on the focused screen
    AuthDialog {}

    IpcHandler {
        target: "applauncher"

        function show(): void {
            Popups.openPopup("applauncher", Popups.focusedScreen());
        }

        function hide(): void {
            if (Popups.activePopup === "applauncher") Popups.closePopup();
        }

        function toggle(): void {
            if (Popups.activePopup === "applauncher") Popups.closePopup();
            else show();
        }
    }

    IpcHandler {
        target: "notifications"

        function show(): void {
            Popups.openPopup("notifshade", Popups.focusedScreen());
        }

        function hide(): void {
            if (Popups.activePopup === "notifshade") Popups.closePopup();
        }

        function toggle(): void {
            if (Popups.activePopup === "notifshade") Popups.closePopup();
            else show();
        }
    }
}
