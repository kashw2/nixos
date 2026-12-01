//@ pragma ShellId desktop-shell
// Fixed id so Quickshell.statePath() stays put. Without it the id is a hash
// of the config path, which is a Nix store path that changes on every edit,
// so saved state such as launcher frecency reset on each rebuild.
import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.Notifications
import Quickshell.Services.Mpris
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "."

// Root of the shell: popup state, brightness, idle inhibit, notifications
// and the bar. Audio, battery, Bluetooth, system stats and weather live in
// the *Service.qml singletons.
ShellRoot {
    id: shell

    property bool showFullDate: true
    // Valid activePopup names: "wifi", "bt", "volume", "brightness", "battery", "notif", "notifshade", "sysMon", "overflow", "weather", "media", "power"
    // The open popup and its screen. setPopup() replaces both at once, so
    // nothing ever pairs one popup's name with another's screen.
    property var popupState: ({ name: "", screen: null })
    readonly property string activePopup: popupState.name
    readonly property var activePopupScreen: popupState.screen
    property string selectedNetworkName: ""
    property string passwordInput: ""
    property string eapIdentityInput: ""
    property string eapPasswordInput: ""
    property bool eapConnecting: false
    property string eapError: ""

    property var wifiDev: {
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) return devs[i];
        }
        return null;
    }

    property var connectedNetwork: {
        if (!wifiDev) return null;
        var nets = wifiDev.networks.values;
        for (var i = 0; i < nets.length; i++) {
            if (nets[i].connected) return nets[i];
        }
        return null;
    }

    readonly property var wiredDev: {
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wired && devs[i].connected) return devs[i];
        }
        return null;
    }
    readonly property bool ethernetConnected: wiredDev !== null
    readonly property string ethernetInterface: wiredDev ? wiredDev.name : ""

    property bool batteryHovered: false
    property var batteryHoveredScreen: null
    property real batteryIconX: 0
    property real batteryIconWidth: 0
    property real popupAnchorX: 0
    property real popupAnchorWidth: 0

    property bool idleInhibited: false

    Process {
        id: idleInhibitor
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=quickshell",
            "--why=Manually inhibited from the bar", "--mode=block",
            "cat"]
        stdinEnabled: true
        running: shell.idleInhibited
    }

    property bool hasBrightness: false
    property int brightnessPercent: 0
    property string backlightDevice: ""
    property int backlightMax: 0

    // Services that should only do work while their popup is open.
    Binding { target: AudioService; property: "meterEnabled"; value: shell.activePopup === "volume" }
    Binding { target: BluetoothService; property: "discover"; value: shell.activePopup === "bt" }

    // Shared animation clock for animated icons: the bar's weather, media
    // and idle icons, plus the weather popup and launcher cards.
    property real weatherAnimTime: 0
    Timer {
        interval: 50
        running: true
        repeat: true
        onTriggered: shell.weatherAnimTime += 0.05
    }

    // MPRIS: set by clicking a source chip in MediaPlayerPopup; cleared when that player goes away.
    property string preferredMprisPlayerDbusName: ""

    readonly property var mprisPlayer: {
        var players = Mpris.players ? Mpris.players.values : [];
        if (players.length === 0) return null;
        if (preferredMprisPlayerDbusName !== "") {
            for (var i = 0; i < players.length; i++) {
                if (players[i].dbusName === preferredMprisPlayerDbusName) return players[i];
            }
        }
        for (var j = 0; j < players.length; j++) {
            if (players[j].isPlaying) return players[j];
        }
        return players[0];
    }

    property color mediaAccent: Theme.accent

    readonly property real mediaProgress: {
        if (!mprisPlayer || !mprisPlayer.length || mprisPlayer.length <= 0) return 0;
        return Math.max(0, Math.min(1, mprisPlayer.position / mprisPlayer.length));
    }

    Timer {
        interval: 1000
        running: shell.mprisPlayer !== null
        repeat: true
        onTriggered: if (shell.mprisPlayer) shell.mprisPlayer.positionChanged()
    }

    property var launchStats: ({})

    FileView {
        id: frecencyFile
        path: Quickshell.statePath("launcher-frecency.json")
        printErrors: false
        onLoaded: {
            try {
                shell.launchStats = JSON.parse(text()) || ({});
            } catch (e) {
                shell.launchStats = ({});
            }
        }
    }

    function noteLaunch(id) {
        if (!id) return;
        var next = {};
        for (var k in shell.launchStats) next[k] = shell.launchStats[k];
        var prev = next[id] || { n: 0, t: 0 };
        next[id] = { n: prev.n + 1, t: Date.now() };
        shell.launchStats = next;
        frecencyFile.setText(JSON.stringify(next));
    }

    function frecency(id) {
        var e = shell.launchStats[id];
        if (!e) return 0;
        var days = (Date.now() - e.t) / 86400000;
        return e.n * Math.exp(-days / 14);
    }

    property color baseAccent: "#89b4fa"

    readonly property int accentWorkspace: {
        var w = Hyprland.focusedWorkspace;
        if (!w || !w.name) return 1;
        var n = parseInt(w.name, 10);
        return isNaN(n) || n < 1 ? 1 : n;
    }

    function shiftHue(c, steps) {
        if (c.hsvHue < 0 || steps === 0) return c;
        return Qt.hsva((c.hsvHue + steps / 8) % 1, c.hsvSaturation, c.hsvValue, 1);
    }

    Binding {
        target: Theme
        property: "accent"
        value: shell.shiftHue(shell.baseAccent, shell.accentWorkspace - 1)
    }

    readonly property string wallpaperUrl: {
        var p = Quickshell.env("QS_WALLPAPER");
        return p ? "file://" + p : "";
    }

    property bool toastVisible: false
    // The history entry the toast shows.
    property var toastNotification: null
    property int toastSeq: 0
    // Newest first, capped at 100. Entries copy the notification's fields so
    // they still render after it closes. `notification` is the live
    // Notification while the server tracks it, and null once it has closed
    // (always null for the shell's own battery warnings).
    property var notifHistory: []
    property int notifCount: 0

    function addNotification(appName, summary, body, appIcon, image, notification) {
        var entry = {
            appName: appName || "Unknown",
            summary: summary || "",
            body: body || "",
            appIcon: appIcon || "",
            image: image || "",
            time: Qt.formatDateTime(new Date(), "h:mm AP"),
            notification: notification || null
        };
        var list = shell.notifHistory.slice();
        list.unshift(entry);
        var trimmed = list.splice(100);
        shell.notifHistory = list;
        shell.notifCount = list.length;
        // Trimmed entries aged out rather than being closed by the user, so
        // their senders are told the notifications expired.
        shell.closeEntries(trimmed, false);
        return entry;
    }

    // Stop tracking the live notifications of entries that have left
    // history, which sends their senders NotificationClosed. Call this only
    // once the entries are out of notifHistory.
    function closeEntries(entries, byUser) {
        for (var i = 0; i < entries.length; i++) {
            var n = entries[i].notification;
            if (!n || !n.tracked) continue;
            if (byUser) n.dismiss();
            else n.expire();
        }
    }

    function clearNotifications() {
        var list = shell.notifHistory;
        shell.notifHistory = [];
        shell.notifCount = 0;
        shell.closeEntries(list, true);
    }

    function dismissNotification(index) {
        var list = shell.notifHistory.slice();
        var removed = list.splice(index, 1);
        shell.notifHistory = list;
        shell.notifCount = list.length;
        shell.closeEntries(removed, true);
    }

    // A notification closed: through closeEntries, by invoking a
    // non-resident notification's action, or because its sender withdrew
    // it. The object is destroyed after this returns, so any entry still
    // holding it is swapped for a copy without it.
    function notificationClosed(notification) {
        var release = entry => {
            var copy = Object.assign({}, entry, { notification: null });
            // An image-data image is served by the notification itself, so
            // it goes away with it.
            if (copy.image.startsWith("image://qsimage/")) copy.image = "";
            return copy;
        };
        var i = shell.notifHistory.findIndex(e => e.notification === notification);
        if (i >= 0) {
            var list = shell.notifHistory.slice();
            list[i] = release(list[i]);
            if (shell.toastNotification === shell.notifHistory[i]) shell.toastNotification = list[i];
            shell.notifHistory = list;
        }
        if (shell.toastNotification && shell.toastNotification.notification === notification)
            shell.toastNotification = release(shell.toastNotification);
    }

    function showToast(entry) {
        shell.toastNotification = entry;
        shell.toastVisible = true;
        shell.toastSeq++;
        toastTimer.restart();
    }

    function showBatteryNotification(threshold) {
        var summary = "Battery low: " + threshold + "%";
        var body = threshold <= 5
            ? "Plug in immediately — battery critical."
            : threshold <= 10
                ? "Battery very low. Connect a charger soon."
                : "Battery low. Consider plugging in.";
        showToast(addNotification("Battery", summary, body, "battery-low", ""));
    }

    Connections {
        target: BatteryService
        function onLowBattery(threshold) { shell.showBatteryNotification(threshold); }
    }

    function setBrightness(pct) {
        brightnessSet.target = pct;
        brightnessSet.running = true;
    }

    // Popups are only built while open: each popup's Variants uses
    // popupScreens() as its model. One that was just closed or replaced
    // lingers until its fade-out ends and it reports back via popupHidden().
    property var lingeringPopups: []

    function setPopup(name, screen) {
        var old = shell.popupState;
        // The popup being replaced lingers. It's added before the switch so
        // it never drops out of its model.
        if (old.name !== "" && old.screen && (old.name !== name || old.screen !== screen)) {
            var kept = shell.lingeringPopups.filter(l => l.name !== old.name || l.screen !== old.screen);
            kept.push({ name: old.name, screen: old.screen });
            shell.lingeringPopups = kept;
        }
        shell.popupState = { name: name, screen: screen };
        // Drop the popup being opened from the lingering list only now, in
        // case it's reopened mid fade-out. Dropping it first would briefly
        // empty its model, so it'd be rebuilt instead of reused.
        if (shell.lingeringPopups.some(l => l.name === name && l.screen === screen))
            shell.lingeringPopups = shell.lingeringPopups.filter(l => l.name !== name || l.screen !== screen);
    }

    // Whether `name` is the popup open on `screen`. Reads popupState rather
    // than activePopup and activePopupScreen, which update one at a time.
    function isOpenOn(name, screen) {
        var state = shell.popupState;
        return state.name === name && state.screen === screen;
    }

    function popupScreens(name) {
        var out = [];
        var state = shell.popupState;
        if (state.name === name && state.screen) out.push(state.screen);
        for (var i = 0; i < shell.lingeringPopups.length; i++) {
            var l = shell.lingeringPopups[i];
            if (l.name === name && l.screen && out.indexOf(l.screen) === -1) out.push(l.screen);
        }
        return out;
    }

    function popupHidden(name, screen) {
        shell.lingeringPopups = shell.lingeringPopups.filter(l => l.name !== name || l.screen !== screen);
    }

    function openPopup(name, screen) {
        shell.setPopup(name, screen);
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

    function togglePopupFrom(item, name, screen) {
        var pos = item.mapToItem(null, 0, 0);
        shell.popupAnchorX = pos.x;
        shell.popupAnchorWidth = item.width;
        shell.togglePopup(name, screen);
    }

    function togglePopup(name, screen) {
        if (shell.activePopup === name) shell.setPopup("", null);
        else shell.setPopup(name, screen);
    }

    function closePopup() {
        shell.setPopup("", null);
    }

    function startEapConnection(ssid, identity, password) {
        // Random v4 UUID for the new profile; it only has to be unique.
        eapConnectionAdd.uuid = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
            var r = Math.floor(Math.random() * 16);
            return (c === "x" ? r : (r & 3) | 8).toString(16);
        });
        eapConnectionAdd.ssid = ssid;
        eapConnectionAdd.identity = identity;
        eapPasswordSet.password = password;
        eapConnectionAdd.running = true;
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        // A notification stays tracked only while it's in history: removing
        // its entry closes it, while the toast timing out leaves it open.
        onNotification: notification => {
            notification.tracked = true;
            notification.closed.connect(() => shell.notificationClosed(notification));
            var entry = shell.addNotification(notification.appName, notification.summary,
                notification.body, notification.appIcon, notification.image, notification);
            // Ones carried over a config reload were already shown.
            if (!notification.lastGeneration) shell.showToast(entry);
        }
    }

    Timer {
        id: toastTimer
        interval: 5000
        onTriggered: shell.toastVisible = false
    }

    // Brightness is read from sysfs. The backlight is the one brightnessctl
    // uses by default, the first entry of /sys/class/backlight in directory
    // order (`ls -U`), found once at startup. Without one nothing below runs.
    Process {
        command: ["ls", "-U", "/sys/class/backlight"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (shell.backlightDevice === "") shell.backlightDevice = data;
            }
        }
    }

    FileView {
        path: shell.backlightDevice ? "/sys/class/backlight/" + shell.backlightDevice + "/max_brightness" : ""
        onLoaded: shell.backlightMax = parseInt(text()) || 0
    }

    FileView {
        id: backlightFile
        path: shell.backlightMax > 0 ? "/sys/class/backlight/" + shell.backlightDevice + "/brightness" : ""
        onLoaded: {
            var raw = parseInt(text());
            if (isNaN(raw)) return;
            // Rounded in single precision like brightnessctl, so a half-way
            // value gives the same percentage as `brightnessctl -m`.
            var pct = Math.round(Math.fround(Math.fround(raw / shell.backlightMax) * 100));
            if (pct !== shell.brightnessPercent) shell.brightnessPercent = pct;
            shell.hasBrightness = true;
        }
        onLoadFailed: shell.hasBrightness = false
    }

    // Setting still goes through brightnessctl, which falls back to logind
    // when the sysfs file isn't writable.
    Process {
        id: brightnessSet
        property int target: 0
        command: ["brightnessctl", "--class=backlight", "--device=" + shell.backlightDevice, "set", target + "%"]
        onRunningChanged: {
            if (!running) backlightFile.reload();
        }
    }

    // sysfs attributes don't send inotify events, so poll. It's one small
    // read, cheap enough to do every second so brightness keys show up fast.
    Timer {
        interval: 1000
        running: shell.hasBrightness
        repeat: true
        onTriggered: backlightFile.reload()
    }

    // The profile is created without its password, which is then set over
    // nmcli's stdin: other users can read a process's arguments from
    // /proc/<pid>/cmdline, but not its stdin. Every step names the profile by
    // UUID, so one that shares its name is never touched.
    Process {
        id: eapConnectionAdd
        property string uuid: ""
        property string ssid: ""
        property string identity: ""
        command: ["nmcli", "connection", "add", "type", "wifi", "connection.uuid", uuid, "con-name", ssid, "ssid", ssid, "wifi-sec.key-mgmt", "wpa-eap", "802-1x.eap", "peap", "802-1x.phase2-auth", "mschapv2", "802-1x.identity", identity]
        onExited: (code, status) => {
            if (code === 0) {
                eapPasswordSet.uuid = uuid;
                eapPasswordSet.stdinEnabled = true;
                eapPasswordSet.running = true;
            } else {
                eapPasswordSet.password = "";
                shell.eapError = "Failed to create connection profile";
                shell.eapConnecting = false;
            }
        }
    }

    Process {
        id: eapPasswordSet
        property string uuid: ""
        property string password: ""
        command: ["nmcli", "connection", "edit", "uuid", uuid]
        // `set` without a value makes nmcli prompt for it and take the next
        // line verbatim; an inline value would lose surrounding spaces.
        // stdin is then closed, so if nmcli wants more input it fails
        // instead of waiting.
        onStarted: {
            write("set 802-1x.password\n" + password + "\nsave\nquit\n");
            password = "";
            stdinEnabled = false;
        }
        onExited: (code, status) => {
            if (code === 0) {
                eapConnectionUp.uuid = uuid;
                eapConnectionUp.running = true;
            } else {
                shell.eapError = "Failed to create connection profile";
                shell.eapConnecting = false;
                eapConnectionDelete.uuid = uuid;
                eapConnectionDelete.running = true;
            }
        }
    }

    Process {
        id: eapConnectionUp
        property string uuid: ""
        command: ["nmcli", "connection", "up", "uuid", uuid]
        onExited: (code, status) => {
            if (code === 0) {
                shell.selectedNetworkName = "";
                shell.eapIdentityInput = "";
                shell.eapPasswordInput = "";
                shell.eapError = "";
                shell.eapConnecting = false;
                shell.closePopup();
            } else {
                shell.eapError = "Authentication failed";
                shell.eapConnecting = false;
                eapConnectionDelete.uuid = uuid;
                eapConnectionDelete.running = true;
            }
        }
    }

    Process {
        id: eapConnectionDelete
        property string uuid: ""
        command: ["nmcli", "connection", "delete", "uuid", uuid]
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Bar - one per screen
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow
            required property var modelData
            screen: modelData

            // Tray overflow kicks in on narrow monitors. Hides lower-priority
            // icons (sysMon, brightness) behind the chevron.
            property bool trayOverflow: width > 0 && width < 1200

            anchors {
                top: true
                left: true
                right: true
            }
            implicitHeight: 40
            color: "transparent"

            AlbumArtColor {
                source: shell.wallpaperUrl
                fallback: "#89b4fa"
                onDominantChanged: shell.baseAccent = dominant
            }

            AlbumArtColor {
                source: shell.mprisPlayer && shell.mprisPlayer.trackArtUrl !== "" ? shell.mprisPlayer.trackArtUrl : ""
                onDominantChanged: shell.mediaAccent = dominant
            }

            Rectangle {
                id: leftIsland
                anchors.left: parent.left
                anchors.leftMargin: 8
                property bool entered: false
                y: entered ? 3 : -height - 4

                Behavior on y {
                    NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.04 }
                }

                Timer { interval: 120; running: true; onTriggered: leftIsland.entered = true }
                height: 32
                width: leftRow.implicitWidth + 32
                radius: 16
                color: Theme.barBg
                border.width: 1
                border.color: Theme.hairline

                RowLayout {
                    id: leftRow
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 0

                    // === Left: Workspace indicators ===
                    Item {
                        id: wsContainer
                        Layout.alignment: Qt.AlignLeft
                        Layout.preferredWidth: wsRow.implicitWidth
                        Layout.preferredHeight: 22
                        implicitWidth: wsRow.implicitWidth
                        implicitHeight: 22

                        property Item activeItem: null

                        Rectangle {
                            id: wsIndicator
                            visible: wsContainer.activeItem !== null
                            x: wsContainer.activeItem ? wsContainer.activeItem.x : 0
                            width: wsContainer.activeItem ? wsContainer.activeItem.width : 0
                            height: parent.height
                            radius: 4
                            color: Theme.accentSoft
                            border.width: 1
                            border.color: Theme.accentGlow

                            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        }

                        Row {
                            id: wsRow
                            spacing: 2
                            height: parent.height

                            Repeater {
                                model: {
                                    var ws = Hyprland.workspaces.values.slice();
                                    ws.sort(function (a, b) {
                                        var an = parseInt(a.name, 10);
                                        var bn = parseInt(b.name, 10);
                                        if (isNaN(an) && isNaN(bn)) return a.name < b.name ? -1 : 1;
                                        if (isNaN(an)) return 1;
                                        if (isNaN(bn)) return -1;
                                        return an - bn;
                                    });
                                    return ws;
                                }

                                Rectangle {
                                    id: wsItem
                                    required property var modelData
                                    property string wsName: modelData && modelData.name ? modelData.name : ""
                                    readonly property int wsNum: {
                                        var n = parseInt(wsName, 10);
                                        return isNaN(n) ? -1 : n;
                                    }
                                    property bool hasCustomName: wsNum < 1
                                    property string label: hasCustomName ? wsName.substring(0, 3) : String(wsNum)
                                    property bool isActive: modelData !== null && Hyprland.focusedWorkspace === modelData
                                    property bool hovered: false
                                    readonly property bool urgent: modelData && modelData.urgent === true && !isActive

                                    visible: wsName !== "" && !wsName.startsWith("special")
                                    implicitWidth: Math.max(24, wsLabel.implicitWidth + 10)
                                    width: visible ? implicitWidth : 0
                                    height: 22
                                    radius: 4
                                    color: !isActive && hovered ? Theme.workspaceHover : "transparent"

                                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                                    onIsActiveChanged: if (isActive && visible) wsContainer.activeItem = wsItem
                                    Component.onCompleted: if (isActive && visible) wsContainer.activeItem = wsItem
                                    Component.onDestruction: if (wsContainer.activeItem === wsItem) wsContainer.activeItem = null

                                    Rectangle {
                                        id: urgentOverlay
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Theme.accentDanger
                                        opacity: 0

                                        SequentialAnimation {
                                            running: wsItem.urgent
                                            loops: Animation.Infinite
                                            onRunningChanged: if (!running) urgentOverlay.opacity = 0

                                            NumberAnimation {
                                                target: urgentOverlay; property: "opacity"
                                                to: 0.55; duration: 420; easing.type: Easing.OutCubic
                                            }
                                            NumberAnimation {
                                                target: urgentOverlay; property: "opacity"
                                                to: 0.10; duration: 620; easing.type: Easing.InOutQuad
                                            }
                                        }
                                    }

                                    Text {
                                        id: wsLabel
                                        anchors.centerIn: parent
                                        text: wsItem.label
                                        color: wsItem.isActive ? Theme.accent : Theme.text
                                        font.pixelSize: Theme.fontBody
                                        font.bold: wsItem.isActive

                                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: wsItem.hovered = true
                                        onExited: wsItem.hovered = false
                                        onClicked: {
                                            shell.closePopup();
                                            wsItem.modelData.activate();
                                        }
                                        onWheel: event => {
                                            shell.closePopup();
                                            Hyprland.dispatch(event.angleDelta.y > 0
                                                ? 'hl.dsp.focus({ workspace = "e-1" })'
                                                : 'hl.dsp.focus({ workspace = "e+1" })');
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // === MPRIS media widget (left-aligned) ===
                    Rectangle {
                        id: mediaArea
                        property bool hovered: false

                        visible: shell.mprisPlayer !== null
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        Layout.leftMargin: 8
                        implicitWidth: mediaRow.implicitWidth + 16
                        implicitHeight: 22
                        radius: 4
                        color: shell.activePopup === "media" ? Theme.surfaceActive
                             : hovered ? Theme.buttonHover : "transparent"

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            height: 2
                            radius: 1
                            width: Math.max(0, parent.width - 16) * shell.mediaProgress
                            color: shell.mediaAccent
                            visible: shell.mediaProgress > 0
                        }

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        Row {
                            id: mediaRow
                            anchors.centerIn: parent
                            spacing: 6

                            MediaPlayerIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                iconColor: shell.mediaAccent
                                iconType: !shell.mprisPlayer ? "stopped"
                                    : shell.mprisPlayer.isPlaying ? "playing" : "paused"
                                animTime: shell.weatherAnimTime
                            }

                            Item {
                                id: mediaTitleClip
                                anchors.verticalCenter: parent.verticalCenter

                                readonly property real maxWidth: Math.max(0, (barWindow.width / 2) - 220)
                                readonly property real overflow: Math.max(0, mediaTitle.implicitWidth - maxWidth)

                                width: Math.min(mediaTitle.implicitWidth, maxWidth)
                                height: mediaTitle.implicitHeight
                                visible: mediaTitle.text !== ""
                                clip: true

                                Text {
                                    id: mediaTitle
                                    text: shell.mprisPlayer && shell.mprisPlayer.trackTitle !== ""
                                        ? shell.mprisPlayer.trackTitle : ""
                                    color: Theme.text
                                    font.pixelSize: Theme.fontTitle
                                }

                                SequentialAnimation {
                                    id: marquee
                                    running: mediaTitleClip.overflow > 0 && mediaArea.hovered
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) mediaTitle.x = 0

                                    PauseAnimation { duration: 700 }
                                    NumberAnimation {
                                        target: mediaTitle; property: "x"
                                        from: 0; to: -mediaTitleClip.overflow
                                        duration: mediaTitleClip.overflow * 26
                                        easing.type: Easing.InOutQuad
                                    }
                                    PauseAnimation { duration: 1200 }
                                    NumberAnimation {
                                        target: mediaTitle; property: "x"
                                        from: -mediaTitleClip.overflow; to: 0
                                        duration: mediaTitleClip.overflow * 26
                                        easing.type: Easing.InOutQuad
                                    }
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 18
                                    visible: mediaTitleClip.overflow > 0 && !marquee.running
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Theme.barBg }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: parent.hovered = true
                            onExited: parent.hovered = false
                            onClicked: shell.togglePopupFrom(mediaArea, "media", barWindow.modelData)
                            onWheel: event => {
                                var p = shell.mprisPlayer;
                                if (!p || !p.canSeek || !p.length || p.length <= 0) return;
                                var step = event.angleDelta.y > 0 ? 5 : -5;
                                p.position = Math.max(0, Math.min(p.length, p.position + step));
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: centreIsland
                anchors.horizontalCenter: parent.horizontalCenter
                property bool entered: false
                y: entered ? 3 : -height - 4

                Behavior on y {
                    NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.04 }
                }

                Timer { interval: 210; running: true; onTriggered: centreIsland.entered = true }
                height: 32
                width: centreRow.implicitWidth + 32
                radius: 16
                color: Theme.barBg
                border.width: 1
                border.color: Theme.hairline

                Row {
                    id: centreRow
                    anchors.centerIn: parent
                    spacing: 8

                    Rectangle {
                        id: dateArea
                        property bool hovered: false

                        width: dateText.implicitWidth + 20
                        height: 22
                        radius: 4
                        color: hovered ? Theme.buttonHover : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        Text {
                            id: dateText
                            anchors.centerIn: parent
                            text: shell.showFullDate
                                ? Qt.formatDateTime(clock.date, "dd/MM/yy h:mm AP")
                                : Qt.formatDateTime(clock.date, "h:mm AP")
                            color: Theme.text
                            font.pixelSize: Theme.fontTitle
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: parent.hovered = true
                            onExited: parent.hovered = false
                            onClicked: shell.showFullDate = !shell.showFullDate
                        }
                    }

                    Rectangle {
                        id: weatherArea
                        property bool hovered: false

                        visible: WeatherService.condition !== ""
                        width: weatherRow.implicitWidth + 16
                        height: 22
                        radius: 4
                        color: shell.activePopup === "weather" ? Theme.surfaceActive
                             : hovered ? Theme.buttonHover : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        Row {
                            id: weatherRow
                            anchors.centerIn: parent
                            spacing: 6

                            WeatherIcon {
                                id: weatherCanvas
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 14
                                iconType: WeatherService.iconType
                                animTime: shell.weatherAnimTime
                            }

                            Text {
                                text: WeatherService.temp
                                color: Theme.text
                                font.pixelSize: Theme.fontTitle
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: WeatherService.effectOverride !== ""
                                text: "(" + (WeatherService.effectOverride === "none" ? "off" : WeatherService.effectOverride) + ")"
                                color: Theme.textDim
                                font.pixelSize: Theme.fontLabel
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onEntered: parent.hovered = true
                            onExited: parent.hovered = false
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    WeatherService.cycleEffect();
                                } else {
                                    shell.togglePopup("weather", barWindow.modelData);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: rightIsland
                anchors.right: parent.right
                anchors.rightMargin: 8
                property bool entered: false
                y: entered ? 3 : -height - 4

                Behavior on y {
                    NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.04 }
                }

                Timer { interval: 300; running: true; onTriggered: rightIsland.entered = true }
                height: 32
                width: rightRow.implicitWidth + 32
                radius: 16
                color: Theme.barBg
                border.width: 1
                border.color: Theme.hairline

                RowLayout {
                    id: rightRow
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 0

                    // === Tray overflow chevron ===
                    BarButton {
                        id: overflowButton
                        visible: barWindow.trayOverflow
                        implicitWidth: 26
                        active: shell.activePopup === "overflow"
                        onClicked: shell.togglePopupFrom(overflowButton, "overflow", barWindow.modelData)

                        Row {
                            anchors.centerIn: parent
                            spacing: 2

                            Repeater {
                                model: 3

                                Rectangle {
                                    width: 3
                                    height: 3
                                    radius: 1.5
                                    color: Theme.iconPrimary
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }

                    // === Battery icon ===
                    BarButton {
                        id: batteryButton
                        visible: BatteryService.available
                        pulseWhen: [BatteryService.charging]
                        implicitWidth: 34
                        active: shell.activePopup === "battery"
                        onEntered: {
                            shell.batteryHovered = true;
                            shell.batteryHoveredScreen = barWindow.modelData;
                            var pos = batteryButton.mapToItem(null, 0, 0);
                            shell.batteryIconX = pos.x;
                            shell.batteryIconWidth = batteryButton.width;
                        }
                        onExited: shell.batteryHovered = false
                        onClicked: shell.togglePopupFrom(batteryButton, "battery", barWindow.modelData)
                        BatteryIcon {
                            anchors.centerIn: parent
                            percent: BatteryService.percent
                            charging: BatteryService.charging
                        }
                    }

                    // === System monitor sparkline (CPU + RAM) ===
                    BarButton {
                        id: sysMonButton
                        visible: !barWindow.trayOverflow
                        implicitWidth: 30
                        active: shell.activePopup === "sysMon"
                        onClicked: shell.togglePopupFrom(sysMonButton, "sysMon", barWindow.modelData)

                        SysMonIcon {
                            anchors.centerIn: parent
                            cpuHistory: SystemStatsService.cpuHistory
                            ramHistory: SystemStatsService.ramHistory
                            netHistory: SystemStatsService.netTotalHistory
                        }
                    }

                    // === Brightness icon ===
                    BarButton {
                        id: brightnessButton
                        visible: shell.hasBrightness && !barWindow.trayOverflow
                        pulseWhen: [shell.brightnessPercent]
                        implicitWidth: 30
                        active: shell.activePopup === "brightness"
                        onClicked: shell.togglePopupFrom(brightnessButton, "brightness", barWindow.modelData)
                        onWheel: delta => shell.setBrightness(Math.max(1, Math.min(100,
                            shell.brightnessPercent + (delta > 0 ? 5 : -5))))
                        BrightnessIcon {
                            anchors.centerIn: parent
                            percent: shell.brightnessPercent
                        }
                    }

                    // === Idle inhibitor toggle ===
                    BarButton {
                        id: idleButton
                        implicitWidth: 26
                        active: shell.idleInhibited
                        onClicked: {
                            shell.idleInhibited = !shell.idleInhibited;
                            idleButton.pulse();
                        }

                        IdleIcon {
                            anchors.centerIn: parent
                            inhibited: shell.idleInhibited
                            iconColor: shell.idleInhibited ? Theme.accent : Theme.iconPrimary
                            steam: shell.weatherAnimTime
                        }
                    }

                    // === Volume icon ===
                    BarButton {
                        id: volumeButton
                        pulseWhen: [AudioService.volumePercent, AudioService.volumeMuted]
                        implicitWidth: 30
                        active: shell.activePopup === "volume"
                        onClicked: shell.togglePopupFrom(volumeButton, "volume", barWindow.modelData)
                        onWheel: delta => AudioService.setVolume(Math.max(0, Math.min(100,
                            AudioService.volumePercent + (delta > 0 ? 5 : -5))))
                        VolumeIcon {
                            anchors.centerIn: parent
                            volume: AudioService.volumePercent
                            muted: AudioService.volumeMuted
                        }
                    }

                    // === Bluetooth icon ===
                    BarButton {
                        id: btButton
                        visible: BluetoothService.available
                        pulseWhen: [BluetoothService.powered]
                        implicitWidth: 30
                        active: shell.activePopup === "bt"
                        onClicked: shell.togglePopupFrom(btButton, "bt", barWindow.modelData)
                        BluetoothIcon {
                            anchors.centerIn: parent
                            powered: BluetoothService.powered
                        }
                    }

                    // === Right: WiFi icon ===
                    BarButton {
                        id: wifiButton
                        pulseWhen: [shell.ethernetConnected, shell.connectedNetwork]
                        implicitWidth: 30
                        active: shell.activePopup === "wifi"
                        onClicked: {
                            shell.togglePopupFrom(wifiButton, "wifi", barWindow.modelData);
                            if (shell.activePopup === "wifi" && shell.wifiDev) shell.wifiDev.scannerEnabled = true;
                            shell.selectedNetworkName = "";
                            shell.passwordInput = "";
                        }
                        WifiIcon {
                            anchors.centerIn: parent
                            visible: !shell.ethernetConnected
                            wifiEnabled: Networking.wifiEnabled
                        }

                        EthernetIcon {
                            anchors.centerIn: parent
                            visible: shell.ethernetConnected
                            active: Networking.wifiEnabled
                        }
                    }

                    // === Power menu ===
                    BarButton {
                        id: powerButton
                        implicitWidth: 26
                        active: shell.activePopup === "power"
                        onClicked: shell.togglePopupFrom(powerButton, "power", barWindow.modelData)

                        PowerIcon {
                            anchors.centerIn: parent
                            iconColor: powerButton.active ? Theme.accent : Theme.iconPrimary
                        }
                    }

                    // === Notification bell icon ===
                    BarButton {
                        id: notifButton
                        implicitWidth: 30
                        active: shell.activePopup === "notif"
                        onClicked: shell.togglePopupFrom(notifButton, "notif", barWindow.modelData)

                        Connections {
                            target: shell
                            function onNotifCountChanged() { if (shell.notifCount > 0) notifButton.pulse(); }
                        }

                        BellIcon {
                            anchors.centerIn: parent
                            count: shell.notifCount
                        }

                        // Unread badge
                        Rectangle {
                            visible: shell.notifCount > 0
                            x: parent.width - 10
                            y: 1
                            width: Math.max(12, badgeText.implicitWidth + 4)
                            height: 12
                            radius: 6
                            color: Theme.accentDanger

                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: shell.notifCount > 99 ? "99+" : shell.notifCount
                                color: "#ffffff"
                                font.pixelSize: 8
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }
    }

    // WiFi popup - one per screen
    WifiPopup { shell: shell }

    // Bluetooth popup - one per screen
    BluetoothPopup { shell: shell }

    // Volume popup - one per screen
    VolumePopup { shell: shell }

    // Brightness popup - one per screen
    BrightnessPopup { shell: shell }

    // Battery tooltip - one per screen
    BatteryTooltip { shell: shell }

    // Battery popup - one per screen
    BatteryPopup { shell: shell }

    // Tray overflow menu - one per screen
    TrayOverflowPopup { shell: shell }

    // System monitor popup - one per screen
    SystemMonitorPopup { shell: shell }

    // Power menu popup - one per screen
    PowerPopup { shell: shell }

    // Notification center popup - one per screen
    NotificationCenter { shell: shell }

    // Weather forecast popup - one per screen
    WeatherPopup { shell: shell }

    // Media player popup - one per screen
    MediaPlayerPopup { shell: shell }

    // Notch notification - one per screen
    NotchNotification { shell: shell }

    // === Weather Effects Overlay ===
    WeatherOverlay { shell: shell }

    // App launcher - one per screen, surfaced via IPC from Hyprland
    AppLauncher { shell: shell }

    // Notification shade - one per screen, surfaced via IPC from Hyprland
    NotificationShade { shell: shell }

    // Polkit authentication agent - password dialog on the focused screen
    AuthDialog {}

    IpcHandler {
        target: "applauncher"

        function show(): void {
            shell.openPopup("applauncher", shell.focusedScreen());
        }

        function hide(): void {
            if (shell.activePopup === "applauncher") shell.closePopup();
        }

        function toggle(): void {
            if (shell.activePopup === "applauncher") shell.closePopup();
            else show();
        }
    }

    IpcHandler {
        target: "notifications"

        function show(): void {
            shell.openPopup("notifshade", shell.focusedScreen());
        }

        function hide(): void {
            if (shell.activePopup === "notifshade") shell.closePopup();
        }

        function toggle(): void {
            if (shell.activePopup === "notifshade") shell.closePopup();
            else show();
        }
    }
}
