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

ShellRoot {
    id: shell

    property bool showFullDate: true
    // Valid activePopup names: "wifi", "bt", "volume", "brightness", "battery", "notif", "notifshade", "sysMon", "overflow", "weather", "media", "power"
    property string activePopup: ""
    property var activePopupScreen: null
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

    property bool ethernetConnected: false
    property string ethernetInterface: ""

    property bool hasBluetooth: false
    property bool bluetoothPowered: false
    property var btPairedDevices: []
    property var btConnectedDevices: []
    property var btBatteryLevels: ({})
    property var btDiscoveredDevices: []
    property bool btScanning: false

    property bool hasBattery: false
    property int batteryPercent: 0
    property bool batteryCharging: false
    property string batteryStatus: ""
    property string batteryTimeRemaining: ""
    property string batteryPowerDraw: ""
    property int batteryHealthPercent: 100
    property var batteryHistory: []
    property int batteryHistoryCount: 0
    property bool batteryHovered: false
    property var batteryHoveredScreen: null
    property real batteryIconX: 0
    property real batteryIconWidth: 0
    property real popupAnchorX: 0
    property real popupAnchorWidth: 0
    property int batteryLastNotifiedThreshold: 0
    readonly property var batteryThresholds: [20, 10, 5]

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

    property int volumePercent: 0
    property bool volumeMuted: false

    property int micGainPercent: 0
    property bool micMuted: false
    property real micLevel: 0

    // Audio devices for the volume popup's output/input selectors.
    // Each entry: { id: int, name: string, isDefault: bool }
    property var audioSinks: []
    property var audioSources: []

    property string weatherCondition: ""
    property string weatherTemp: ""
    property string weatherCustomCity: ""
    property bool weatherEffectsEnabled: true
    property string weatherEffectOverride: ""
    property string weatherEffectType: {
        if (!weatherEffectsEnabled) return "none";
        var c = weatherEffectOverride !== "" ? weatherEffectOverride : weatherCondition;
        if (c === "") return "none";
        if (c.indexOf("thunder") !== -1) return "thunder";
        if (c.indexOf("snow") !== -1 || c.indexOf("sleet") !== -1 || c.indexOf("blizzard") !== -1 || c.indexOf("ice") !== -1) return "snow";
        if (c.indexOf("rain") !== -1 || c.indexOf("drizzle") !== -1 || c.indexOf("shower") !== -1) return "rain";
        return "none";
    }
    function cycleWeatherEffect() {
        var modes = ["", "none", "rain", "snow", "thunder"];
        var idx = modes.indexOf(weatherEffectOverride);
        weatherEffectOverride = modes[(idx + 1) % modes.length];
    }

    function conditionToIconType(c) {
        if (!c) return "cloudy";
        if (c.indexOf("thunder") !== -1) return "thunder";
        if (c.indexOf("snow") !== -1 || c.indexOf("sleet") !== -1 || c.indexOf("blizzard") !== -1 || c.indexOf("ice") !== -1) return "snow";
        if (c.indexOf("rain") !== -1 || c.indexOf("drizzle") !== -1 || c.indexOf("shower") !== -1) return "rain";
        if (c.indexOf("mist") !== -1 || c.indexOf("fog") !== -1 || c.indexOf("haze") !== -1) return "fog";
        if (c.indexOf("partly") !== -1 || c.indexOf("patchy") !== -1) return "partlycloudy";
        if (c.indexOf("cloud") !== -1 || c.indexOf("overcast") !== -1) return "cloudy";
        if (c.indexOf("sunny") !== -1 || c.indexOf("clear") !== -1) return "sunny";
        return "cloudy";
    }

    function weatherCodeToIconType(code) {
        if (code === 0) return "sunny";
        if (code === 1 || code === 2) return "partlycloudy";
        if (code === 3) return "cloudy";
        if (code === 45 || code === 48) return "fog";
        if (code === 95 || code === 96 || code === 99) return "thunder";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "rain";
        return "cloudy";
    }

    function dayNameFor(dateStr) {
        var parts = dateStr.split("-");
        var dt = new Date(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2]));
        var names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        return names[dt.getDay()];
    }

    function compassFor(deg) {
        if (deg === null || deg === undefined) return "";
        var dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
        return dirs[Math.round(deg / 45) % 8];
    }

    function setWeatherCity(name) {
        var trimmed = (name || "").trim();
        var changed = trimmed !== shell.weatherCustomCity;
        shell.weatherCustomCity = trimmed;
        weatherCitySave.city = trimmed;
        weatherCitySave.running = true;
        // If the value didn't change, onWeatherCustomCityChanged won't fire —
        // refetch manually so re-applying the same city still retries the fetch.
        if (!changed) refetchWeather();
    }

    function refetchWeather() {
        shell.weatherForecast = [];
        shell.weatherCondition = "";
        shell.weatherTemp = "";
        shell.weatherLocationName = "";
        weatherCheck.running = false;
        weatherForecastCheck.running = false;
        // Defer running=true to the next event loop tick. Setting false→true
        // in the same call stack races: the `command` binding may not have
        // re-evaluated yet, and Process can treat the rapid toggle as a no-op
        // — leaving the fetch using the previous city.
        Qt.callLater(weatherRestart);
    }

    function weatherRestart() {
        weatherCheck.running = true;
        weatherForecastCheck.running = true;
    }

    onWeatherCustomCityChanged: refetchWeather()

    // Each entry: { date, weatherCode, tempMax, tempMin, precipChance }
    property var weatherForecast: []
    property var weatherHourly: []
    property string weatherLocationName: ""

    // Shared animation clock for weather icons.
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

    readonly property string frecencyPath: Quickshell.statePath("launcher-frecency.json")
    property var launchStats: ({})

    FileView {
        path: shell.frecencyPath
        preload: true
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
        Quickshell.execDetached(["sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf %s \"$2\" > \"$1\"",
            "sh", shell.frecencyPath, JSON.stringify(next)]);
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
    property var toastNotification: null
    property int toastSeq: 0
    property var notifHistory: []
    property int notifCount: 0

    // System monitor
    property real cpuPercent: 0
    property var cpuHistory: []
    property int cpuHistoryCount: 0
    property real cpuPrevIdle: 0
    property real cpuPrevTotal: 0
    property real ramPercent: 0
    property real ramUsedGb: 0
    property real ramTotalGb: 0
    property var ramHistory: []
    property int ramHistoryCount: 0
    property int cpuTemp: 0
    property string diskUsed: ""
    property string diskTotal: ""
    property int diskPercent: 0
    property real netRxBytes: 0
    property real netTxBytes: 0
    property real netPrevRx: 0
    property real netPrevTx: 0
    property real netPrevTime: 0
    property real netRxRate: 0
    property real netTxRate: 0
    property var netRxHistory: []
    property var netTxHistory: []

    readonly property var netTotalHistory: {
        var rx = netRxHistory, tx = netTxHistory;
        var n = Math.min(rx.length, tx.length);
        var out = [];
        for (var i = 0; i < n; i++) out.push(rx[rx.length - n + i] + tx[tx.length - n + i]);
        return out;
    }
    property int netHistoryCount: 0
    property real netRxPeak: 1

    function formatBytesPerSec(bps) {
        if (bps < 1024) return bps.toFixed(0) + " B/s";
        if (bps < 1024 * 1024) return (bps / 1024).toFixed(1) + " KB/s";
        if (bps < 1024 * 1024 * 1024) return (bps / (1024 * 1024)).toFixed(1) + " MB/s";
        return (bps / (1024 * 1024 * 1024)).toFixed(2) + " GB/s";
    }

    function pushHistory(arr, value, maxLen) {
        var copy = arr.slice();
        copy.push(value);
        if (copy.length > maxLen) copy = copy.slice(copy.length - maxLen);
        return copy;
    }

    function addNotification(appName, summary, body, appIcon, image) {
        var list = shell.notifHistory.slice();
        list.unshift({
            appName: appName || "Unknown",
            summary: summary || "",
            body: body || "",
            appIcon: appIcon || "",
            image: image || "",
            time: Qt.formatDateTime(new Date(), "h:mm AP")
        });
        if (list.length > 100) list = list.slice(0, 100);
        shell.notifHistory = list;
        shell.notifCount = list.length;
    }

    function clearNotifications() {
        shell.notifHistory = [];
        shell.notifCount = 0;
    }

    function dismissNotification(index) {
        var list = shell.notifHistory.slice();
        list.splice(index, 1);
        shell.notifHistory = list;
        shell.notifCount = list.length;
    }

    function showBatteryNotification(threshold) {
        var summary = "Battery low: " + threshold + "%";
        var body = threshold <= 5
            ? "Plug in immediately — battery critical."
            : threshold <= 10
                ? "Battery very low. Connect a charger soon."
                : "Battery low. Consider plugging in.";
        addNotification("Battery", summary, body, "battery-low", "");
        toastNotification = {
            appName: "Battery",
            summary: summary,
            body: body,
            appIcon: "battery-low",
            image: ""
        };
        toastVisible = true;
        toastSeq++;
        toastTimer.restart();
    }

    function checkBatteryNotifications() {
        if (!hasBattery) return;
        if (batteryCharging) {
            batteryLastNotifiedThreshold = 0;
            return;
        }
        if (batteryPercent > batteryThresholds[0]) {
            batteryLastNotifiedThreshold = 0;
            return;
        }
        for (var i = 0; i < batteryThresholds.length; i++) {
            var t = batteryThresholds[i];
            if (batteryPercent <= t && batteryLastNotifiedThreshold < t) {
                batteryLastNotifiedThreshold = t;
                showBatteryNotification(t);
                break;
            }
        }
    }

    function setBrightness(pct) {
        brightnessSet.target = pct;
        brightnessSet.running = true;
    }

    function setVolume(pct) { audioCtrl.setVolume(pct); }
    function toggleVolumeMute() { audioCtrl.toggleVolumeMute(); }
    function setMicGain(pct) { audioCtrl.setMicGain(pct); }
    function toggleMicMute() { audioCtrl.toggleMicMute(); }
    function setDefaultAudioDevice(id) { audioCtrl.setDefaultDevice(id); }

    onActivePopupChanged: {
        if (activePopup === "volume") audioCtrl.refreshDevices();
    }

    onBatteryPercentChanged: checkBatteryNotifications()
    onBatteryChargingChanged: checkBatteryNotifications()

    function openPopup(name, screen) {
        shell.activePopup = name;
        shell.activePopupScreen = screen;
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
        if (shell.activePopup === name) {
            shell.activePopup = "";
            shell.activePopupScreen = null;
        } else {
            openPopup(name, screen);
        }
    }

    function closePopup() {
        shell.activePopup = "";
        shell.activePopupScreen = null;
    }

    function toggleBluetooth() { btCtrl.toggle(); }
    function connectBluetoothDevice(mac) { btCtrl.connectDevice(mac); }
    function disconnectBluetoothDevice(mac) { btCtrl.disconnectDevice(mac); }
    function pairBluetoothDevice(mac) { btCtrl.pairDevice(mac); }
    function refreshBluetooth() { btCtrl.refresh(); }

    function startEapConnection(ssid, identity, password) {
        eapConnectionAdd.ssid = ssid;
        eapConnectionAdd.identity = identity;
        eapConnectionAdd.password = password;
        eapConnectionAdd.running = true;
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: notification => {
            notification.tracked = true;
            shell.addNotification(notification.appName, notification.summary, notification.body, notification.appIcon, notification.image);
            shell.toastNotification = notification;
            shell.toastVisible = true;
            shell.toastSeq++;
            toastTimer.restart();
        }
    }

    Timer {
        id: toastTimer
        interval: 5000
        onTriggered: shell.toastVisible = false
    }

    Process {
        id: batCheck
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/capacity 2>/dev/null && echo STATUS:$(cat /sys/class/power_supply/BAT*/status 2>/dev/null)"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                if (line.startsWith("STATUS:")) {
                    var status = line.substring(7);
                    shell.batteryStatus = status;
                    shell.batteryCharging = (status === "Charging" || status === "Full");
                } else {
                    var val = parseInt(line);
                    if (!isNaN(val)) {
                        shell.hasBattery = true;
                        shell.batteryPercent = val;
                    }
                }
            }
        }
    }

    Process {
        id: batteryTimeCheck
        command: ["upower", "-i", "/org/freedesktop/UPower/devices/battery_BAT0"]
        running: true
        property bool found: false
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                if (line.startsWith("time to empty:") || line.startsWith("time to full:")) {
                    shell.batteryTimeRemaining = line.split(":").slice(1).join(":").trim();
                    batteryTimeCheck.found = true;
                }
            }
        }
        onExited: {
            if (!found) shell.batteryTimeRemaining = "";
            found = false;
        }
    }

    Process {
        id: batteryPowerCheck
        command: ["sh", "-c", "cat /sys/class/power_supply/BAT*/power_now 2>/dev/null || (echo CALC && cat /sys/class/power_supply/BAT*/current_now /sys/class/power_supply/BAT*/voltage_now 2>/dev/null)"]
        running: true
        property var values: []
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                if (line === "CALC") {
                    batteryPowerCheck.values = ["CALC"];
                } else {
                    batteryPowerCheck.values.push(line);
                }
            }
        }
        onExited: {
            var v = values;
            if (v.length > 0 && v[0] !== "CALC") {
                var uw = parseInt(v[0]);
                if (!isNaN(uw) && uw > 0) {
                    shell.batteryPowerDraw = (uw / 1000000).toFixed(1) + "W";
                } else {
                    shell.batteryPowerDraw = "";
                }
            } else if (v.length >= 3 && v[0] === "CALC") {
                var ua = parseInt(v[1]);
                var uv = parseInt(v[2]);
                if (!isNaN(ua) && !isNaN(uv) && ua > 0 && uv > 0) {
                    shell.batteryPowerDraw = (ua * uv / 1e12).toFixed(1) + "W";
                } else {
                    shell.batteryPowerDraw = "";
                }
            } else {
                shell.batteryPowerDraw = "";
            }
            values = [];
        }
    }

    Process {
        id: batteryHealthCheck
        command: ["sh", "-c", "echo DESIGN:$(cat /sys/class/power_supply/BAT*/energy_full_design 2>/dev/null || cat /sys/class/power_supply/BAT*/charge_full_design 2>/dev/null) && echo FULL:$(cat /sys/class/power_supply/BAT*/energy_full 2>/dev/null || cat /sys/class/power_supply/BAT*/charge_full 2>/dev/null)"]
        running: true
        property int designEnergy: 0
        property int fullEnergy: 0
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                if (line.startsWith("DESIGN:")) {
                    batteryHealthCheck.designEnergy = parseInt(line.substring(7)) || 0;
                } else if (line.startsWith("FULL:")) {
                    batteryHealthCheck.fullEnergy = parseInt(line.substring(5)) || 0;
                }
            }
        }
        onExited: {
            if (designEnergy > 0 && fullEnergy > 0) {
                shell.batteryHealthPercent = Math.round(fullEnergy / designEnergy * 100);
            }
            designEnergy = 0;
            fullEnergy = 0;
        }
    }

    Process {
        id: brightnessCheck
        command: ["sh", "-c", "brightnessctl -m | head -1"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                var parts = line.split(",");
                if (parts.length >= 4) {
                    shell.hasBrightness = true;
                    var pct = parseInt(parts[3]);
                    if (!isNaN(pct)) shell.brightnessPercent = pct;
                }
            }
        }
    }

    Process {
        id: brightnessSet
        property int target: 0
        command: ["brightnessctl", "set", target + "%"]
        onRunningChanged: {
            if (!running) brightnessCheck.running = true;
        }
    }

    AudioController {
        id: audioCtrl
        shell: shell
    }

    Process {
        id: ethCheck
        command: ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var parts = data.toString().split(":");
                if (parts.length >= 3 && parts[1] === "ethernet" && parts[2] === "connected") {
                    shell.ethernetConnected = true;
                    shell.ethernetInterface = parts[0];
                }
            }
        }
    }

    Process {
        id: eapConnectionAdd
        property string ssid: ""
        property string identity: ""
        property string password: ""
        command: ["nmcli", "connection", "add", "type", "wifi", "con-name", ssid, "ssid", ssid, "wifi-sec.key-mgmt", "wpa-eap", "802-1x.eap", "peap", "802-1x.phase2-auth", "mschapv2", "802-1x.identity", identity, "802-1x.password", password]
        onExited: (code, status) => {
            if (code === 0) {
                eapConnectionUp.ssid = ssid;
                eapConnectionUp.running = true;
            } else {
                shell.eapError = "Failed to create connection profile";
                shell.eapConnecting = false;
            }
        }
    }

    Process {
        id: eapConnectionUp
        property string ssid: ""
        command: ["nmcli", "connection", "up", ssid]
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
                eapConnectionDelete.ssid = ssid;
                eapConnectionDelete.running = true;
            }
        }
    }

    Process {
        id: eapConnectionDelete
        property string ssid: ""
        command: ["nmcli", "connection", "delete", ssid]
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            shell.ethernetConnected = false;
            shell.ethernetInterface = "";
            ethCheck.running = true;
            batCheck.running = true;
            batteryTimeCheck.running = true;
            batteryPowerCheck.running = true;
            batteryHealthCheck.running = true;
            brightnessCheck.running = true;
            audioCtrl.refresh();
            if (shell.activePopup === "volume") audioCtrl.refreshDevices();
            btCtrl.refresh();
            cpuCheck.running = true;
            ramCheck.running = true;
            tempCheck.running = true;
            netCheck.running = true;
            shell.cpuHistory = pushHistory(shell.cpuHistory, shell.cpuPercent, 60);
            shell.cpuHistoryCount = shell.cpuHistory.length;
            shell.ramHistory = pushHistory(shell.ramHistory, shell.ramPercent, 60);
            shell.ramHistoryCount = shell.ramHistory.length;
            if (shell.hasBattery) {
                shell.batteryHistory = pushHistory(shell.batteryHistory, shell.batteryPercent, 720);
                shell.batteryHistoryCount = shell.batteryHistory.length;
            }
        }
    }

    BluetoothController {
        id: btCtrl
        shell: shell
    }

    Process {
        id: weatherCityLoad
        command: ["sh", "-c", "cat \"$HOME/.config/quickshell/weather-city\" 2>/dev/null"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var s = data.toString().trim();
                if (s !== "") shell.weatherCustomCity = s;
            }
        }
    }

    Process {
        id: weatherCitySave
        property string city: ""
        command: ["sh", "-c", "mkdir -p \"$HOME/.config/quickshell\" && printf '%s' \"$1\" > \"$HOME/.config/quickshell/weather-city\"", "sh", city]
    }

    Process {
        id: weatherCheck
        command: shell.weatherCustomCity !== ""
            ? ["curl", "-sf", "--max-time", "5", "wttr.in/" + encodeURIComponent(shell.weatherCustomCity) + "?format=%C"]
            : ["curl", "-sf", "--max-time", "5", "wttr.in/?format=%C"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                // wttr.in supplies only the textual condition (drives the icon);
                // the displayed temperature comes from Open-Meteo's `current`.
                var cond = data.toString().trim();
                if (cond !== "") shell.weatherCondition = cond.toLowerCase();
            }
        }
    }

    Timer {
        interval: 600000
        running: true
        repeat: true
        onTriggered: weatherCheck.running = true
    }

    // 7-day forecast via Open-Meteo. If a custom city is set, geocode it via
    // Open-Meteo; otherwise resolve from IP via ipinfo.io.
    Process {
        id: weatherForecastCheck
        command: ["sh", "-c", "enc=\"$1\"; if [ -n \"$enc\" ]; then geo=$(curl -sf --max-time 5 \"https://geocoding-api.open-meteo.com/v1/search?name=$enc&count=1\"); [ -z \"$geo\" ] && exit 0; lat=$(printf '%s' \"$geo\" | grep -oE '\"latitude\":[^,}]*' | head -1 | sed 's/.*://' | tr -d ' '); lon=$(printf '%s' \"$geo\" | grep -oE '\"longitude\":[^,}]*' | head -1 | sed 's/.*://' | tr -d ' '); city=$(printf '%s' \"$geo\" | grep -oE '\"name\":\"[^\"]*\"' | head -1 | sed -E 's/.*\"([^\"]*)\"$/\\1/'); { [ -z \"$lat\" ] || [ -z \"$lon\" ]; } && exit 0; else info=$(curl -sf --max-time 5 https://ipinfo.io/json); [ -z \"$info\" ] && exit 0; loc=$(printf '%s' \"$info\" | grep -oE '\"loc\": *\"[^\"]*\"' | sed -E 's/.*\"([^\"]*)\"$/\\1/'); city=$(printf '%s' \"$info\" | grep -oE '\"city\": *\"[^\"]*\"' | sed -E 's/.*\"([^\"]*)\"$/\\1/'); [ -z \"$loc\" ] && exit 0; lat=${loc%,*}; lon=${loc#*,}; fi; data=$(curl -sf --max-time 5 \"https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&current=temperature_2m&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max,wind_direction_10m_dominant&hourly=relative_humidity_2m,temperature_2m,weather_code&timezone=auto&forecast_days=7\" | tr -d '\\n'); [ -z \"$data\" ] && exit 0; printf '%s|%s\\n' \"$city\" \"$data\"", "sh", shell.weatherCustomCity !== "" ? encodeURIComponent(shell.weatherCustomCity) : ""]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString();
                var sep = line.indexOf("|");
                if (sep < 0) return;
                var city = line.substring(0, sep);
                var json = line.substring(sep + 1).trim();
                if (json === "") return;
                try {
                    var parsed = JSON.parse(json);
                    if (!parsed.daily) return;
                    var d = parsed.daily;

                    // Aggregate hourly humidity into a daily mean keyed by date.
                    var humByDate = {};
                    var h = parsed.hourly;
                    if (h && h.time && h.relative_humidity_2m) {
                        for (var hi = 0; hi < h.time.length; hi++) {
                            var dk = h.time[hi].substring(0, 10);
                            if (!humByDate[dk]) humByDate[dk] = { sum: 0, n: 0 };
                            humByDate[dk].sum += h.relative_humidity_2m[hi];
                            humByDate[dk].n += 1;
                        }
                    }

                    var days = [];
                    for (var i = 0; i < d.time.length; i++) {
                        var bucket = humByDate[d.time[i]];
                        var humAvg = bucket && bucket.n > 0 ? Math.round(bucket.sum / bucket.n) : null;
                        days.push({
                            date: d.time[i],
                            weatherCode: d.weather_code[i],
                            tempMax: Math.round(d.temperature_2m_max[i]),
                            tempMin: Math.round(d.temperature_2m_min[i]),
                            precipChance: d.precipitation_probability_max[i] != null ? d.precipitation_probability_max[i] : 0,
                            windSpeed: d.wind_speed_10m_max && d.wind_speed_10m_max[i] != null ? Math.round(d.wind_speed_10m_max[i]) : null,
                            windDir: d.wind_direction_10m_dominant && d.wind_direction_10m_dominant[i] != null ? d.wind_direction_10m_dominant[i] : null,
                            humidity: humAvg
                        });
                    }
                    // Current temperature comes from Open-Meteo's `current`
                    // block — the authoritative observation. wttr.in only feeds
                    // the textual condition (which drives the icon).
                    if (parsed.current && parsed.current.temperature_2m != null)
                        shell.weatherTemp = Math.round(parsed.current.temperature_2m) + "°C";
                    shell.weatherLocationName = city;
                    shell.weatherForecast = days;

                    // Next 24 hours from now, for the hourly strip.
                    var hourly = [];
                    if (h && h.time && h.temperature_2m) {
                        var n = new Date();
                        var p2 = function(v) { return (v < 10 ? "0" : "") + v; };
                        var nowIso = n.getFullYear() + "-" + p2(n.getMonth() + 1) + "-"
                            + p2(n.getDate()) + "T" + p2(n.getHours());
                        var start = -1;
                        for (var si = 0; si < h.time.length; si++) {
                            if (h.time[si].substring(0, 13) >= nowIso) { start = si; break; }
                        }
                        if (start >= 0) {
                            for (var oi = start; oi < Math.min(start + 24, h.time.length); oi++) {
                                hourly.push({
                                    time: h.time[oi],
                                    hour: parseInt(h.time[oi].substring(11, 13)),
                                    temp: Math.round(h.temperature_2m[oi]),
                                    weatherCode: h.weather_code ? h.weather_code[oi] : 0
                                });
                            }
                        }
                    }
                    shell.weatherHourly = hourly;
                } catch(e) {}
            }
        }
    }

    Timer {
        interval: 3600000
        running: true
        repeat: true
        onTriggered: weatherForecastCheck.running = true
    }

    Process {
        id: cpuCheck
        command: ["sh", "-c", "head -1 /proc/stat"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                var parts = line.split(/\s+/);
                if (parts.length < 5) return;
                var idle = parseInt(parts[4]) + (parseInt(parts[5]) || 0);
                var total = 0;
                for (var i = 1; i < parts.length; i++) total += parseInt(parts[i]) || 0;
                if (shell.cpuPrevTotal > 0) {
                    var diffIdle = idle - shell.cpuPrevIdle;
                    var diffTotal = total - shell.cpuPrevTotal;
                    if (diffTotal > 0) {
                        shell.cpuPercent = Math.round((1 - diffIdle / diffTotal) * 100);
                    }
                }
                shell.cpuPrevIdle = idle;
                shell.cpuPrevTotal = total;
            }
        }
    }

    Process {
        id: ramCheck
        command: ["sh", "-c", "grep -E '^(MemTotal|MemAvailable):' /proc/meminfo"]
        running: true
        property real memTotal: 0
        property real memAvail: 0
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                if (line.startsWith("MemTotal:")) {
                    ramCheck.memTotal = parseInt(line.split(/\s+/)[1]) || 0;
                } else if (line.startsWith("MemAvailable:")) {
                    ramCheck.memAvail = parseInt(line.split(/\s+/)[1]) || 0;
                }
            }
        }
        onExited: {
            if (memTotal > 0) {
                shell.ramTotalGb = Math.round(memTotal / 1048576 * 10) / 10;
                var used = memTotal - memAvail;
                shell.ramUsedGb = Math.round(used / 1048576 * 10) / 10;
                shell.ramPercent = Math.round(used / memTotal * 100);
            }
            memTotal = 0;
            memAvail = 0;
        }
    }

    Process {
        id: tempCheck
        // Desktop AMD boards often expose no ACPI thermal zones; fall back to
        // the CPU hwmon driver, matched by name since hwmon indices aren't stable.
        command: ["sh", "-c", "t=$(cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -rn | head -1); if [ -z \"$t\" ]; then for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in k10temp|zenpower|coretemp) t=$(cat $h/temp1_input); break;; esac; done; fi; echo $t"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                var val = parseInt(data.toString().trim());
                if (!isNaN(val)) shell.cpuTemp = Math.round(val / 1000);
            }
        }
    }

    Process {
        id: diskCheck
        command: ["df", "-h", "/"]
        running: true
        property bool headerSkipped: false
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                if (!diskCheck.headerSkipped) { diskCheck.headerSkipped = true; return; }
                var parts = line.split(/\s+/);
                if (parts.length >= 5) {
                    shell.diskTotal = parts[1];
                    shell.diskUsed = parts[2];
                    shell.diskPercent = parseInt(parts[4]) || 0;
                }
            }
        }
        onExited: { headerSkipped = false; }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: diskCheck.running = true
    }

    Process {
        id: netCheck
        command: ["sh", "-c", "cat /proc/net/dev"]
        running: true
        property real accRx: 0
        property real accTx: 0
        stdout: SplitParser {
            onRead: data => {
                var line = data.toString().trim();
                var idx = line.indexOf(":");
                if (idx < 0) return;
                var iface = line.substring(0, idx).trim();
                if (iface === "lo" || iface.indexOf("docker") === 0
                    || iface.indexOf("veth") === 0 || iface.indexOf("br-") === 0
                    || iface.indexOf("virbr") === 0 || iface.indexOf("tun") === 0
                    || iface.indexOf("tap") === 0) return;
                var parts = line.substring(idx + 1).trim().split(/\s+/);
                if (parts.length < 16) return;
                netCheck.accRx += parseFloat(parts[0]) || 0;
                netCheck.accTx += parseFloat(parts[8]) || 0;
            }
        }
        onExited: {
            var now = Date.now() / 1000;
            if (shell.netPrevTime > 0 && now > shell.netPrevTime) {
                var dt = now - shell.netPrevTime;
                var rxR = Math.max(0, (accRx - shell.netPrevRx) / dt);
                var txR = Math.max(0, (accTx - shell.netPrevTx) / dt);
                shell.netRxRate = rxR;
                shell.netTxRate = txR;
                var rxH = pushHistory(shell.netRxHistory, rxR, 60);
                var txH = pushHistory(shell.netTxHistory, txR, 60);
                shell.netRxHistory = rxH;
                shell.netTxHistory = txH;
                shell.netHistoryCount = rxH.length;
                var peak = 1;
                for (var i = 0; i < rxH.length; i++) {
                    if (rxH[i] > peak) peak = rxH[i];
                    if (txH[i] > peak) peak = txH[i];
                }
                shell.netRxPeak = peak;
            }
            shell.netPrevRx = accRx;
            shell.netPrevTx = accTx;
            shell.netPrevTime = now;
            shell.netRxBytes = accRx;
            shell.netTxBytes = accTx;
            accRx = 0;
            accTx = 0;
        }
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

                            Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.Linear } }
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

                        visible: shell.weatherCondition !== ""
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
                                iconType: shell.conditionToIconType(shell.weatherCondition)
                                animTime: shell.weatherAnimTime
                            }

                            Text {
                                text: shell.weatherTemp
                                color: Theme.text
                                font.pixelSize: Theme.fontTitle
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Text {
                                visible: shell.weatherEffectOverride !== ""
                                text: "(" + (shell.weatherEffectOverride === "none" ? "off" : shell.weatherEffectOverride) + ")"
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
                                    shell.cycleWeatherEffect();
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
                        visible: shell.hasBattery
                        pulseWhen: [shell.batteryCharging]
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
                            percent: shell.batteryPercent
                            charging: shell.batteryCharging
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
                            cpuHistory: shell.cpuHistory
                            ramHistory: shell.ramHistory
                            netHistory: shell.netTotalHistory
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
                        pulseWhen: [shell.volumePercent, shell.volumeMuted]
                        implicitWidth: 30
                        active: shell.activePopup === "volume"
                        onClicked: shell.togglePopupFrom(volumeButton, "volume", barWindow.modelData)
                        onWheel: delta => shell.setVolume(Math.max(0, Math.min(100,
                            shell.volumePercent + (delta > 0 ? 5 : -5))))
                        VolumeIcon {
                            anchors.centerIn: parent
                            volume: shell.volumePercent
                            muted: shell.volumeMuted
                        }
                    }

                    // === Bluetooth icon ===
                    BarButton {
                        id: btButton
                        visible: shell.hasBluetooth
                        pulseWhen: [shell.bluetoothPowered]
                        implicitWidth: 30
                        active: shell.activePopup === "bt"
                        onClicked: {
                            shell.togglePopupFrom(btButton, "bt", barWindow.modelData);
                            if (shell.activePopup === "bt") shell.refreshBluetooth();
                        }
                        BluetoothIcon {
                            anchors.centerIn: parent
                            powered: shell.bluetoothPowered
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
                            enabled: Networking.wifiEnabled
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
