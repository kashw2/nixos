pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import QtQuick

// Battery state from UPower over D-Bus; updates arrive as UPower emits them.
Singleton {
    id: root

    // The physical battery decides whether a battery exists at all and
    // supplies health, which UPower's aggregate display device doesn't report.
    readonly property var battery: {
        var devs = UPower.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].isLaptopBattery && devs[i].isPresent) return devs[i];
        }
        return null;
    }

    // Aggregate across all batteries; drives charge, state and estimates.
    readonly property var device: UPower.displayDevice

    // Also wait for the display device's properties, or percent would read 0
    // briefly and could fire a false low-battery warning.
    readonly property bool available: battery !== null && device.ready
    readonly property int percent: available ? Math.round(device.percentage * 100) : 0
    readonly property int deviceState: available ? device.state : UPowerDeviceState.Unknown
    readonly property bool charging: deviceState === UPowerDeviceState.Charging
        || deviceState === UPowerDeviceState.FullyCharged

    readonly property string status: {
        switch (deviceState) {
        case UPowerDeviceState.Charging: return "Charging";
        case UPowerDeviceState.Discharging: return "Discharging";
        case UPowerDeviceState.FullyCharged: return "Full";
        case UPowerDeviceState.Empty: return "Empty";
        case UPowerDeviceState.PendingCharge:
        case UPowerDeviceState.PendingDischarge: return "Not charging";
        default: return available ? "Unknown" : "";
        }
    }

    readonly property string timeRemaining: {
        if (!available || deviceState === UPowerDeviceState.FullyCharged) return "";
        return formatDuration(deviceState === UPowerDeviceState.Charging ? device.timeToFull : device.timeToEmpty);
    }

    readonly property string powerDraw: {
        var watts = available ? Math.abs(device.changeRate) : 0;
        return watts > 0 ? watts.toFixed(1) + "W" : "";
    }

    readonly property int healthPercent: battery && battery.healthSupported
        ? Math.round(battery.healthPercentage) : 100

    function formatDuration(secs) {
        if (!secs || secs <= 0) return "";
        var mins = Math.round(secs / 60);
        var h = Math.floor(mins / 60);
        var m = mins % 60;
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }

    // One sample every 5 s, 720 samples = the last hour.
    property var history: []
    property int historyCount: 0

    Timer {
        interval: 5000
        running: root.available
        repeat: true
        onTriggered: {
            var copy = root.history.slice();
            copy.push(root.percent);
            if (copy.length > 720) copy = copy.slice(copy.length - 720);
            root.history = copy;
            root.historyCount = copy.length;
        }
    }

    // Low-battery warnings: fire once per threshold while discharging.
    readonly property var thresholds: [20, 10, 5]
    property int lastNotifiedThreshold: 0
    signal lowBattery(int threshold)

    onPercentChanged: checkLow()
    onChargingChanged: checkLow()

    function checkLow() {
        if (!available) return;
        if (charging || percent > thresholds[0]) {
            lastNotifiedThreshold = 0;
            return;
        }
        // Warn for the smallest threshold crossed, and only once it's lower
        // than the last one warned about, so 20 -> 10 -> 5 each fire once
        // and starting at 8% reports 10%, not 20%.
        var crossed = 0;
        for (var i = 0; i < thresholds.length; i++) {
            if (percent <= thresholds[i]) crossed = thresholds[i];
        }
        if (crossed > 0 && (lastNotifiedThreshold === 0 || crossed < lastNotifiedThreshold)) {
            lastNotifiedThreshold = crossed;
            lowBattery(crossed);
        }
    }
}
