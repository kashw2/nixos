pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// CPU, RAM, temperature, disk and network stats. /proc and /sys are read
// in-process with FileView; only `df` (once a minute) spawns a process.
Singleton {
    id: root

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
    property var tempHistory: []
    property int tempHistoryCount: 0

    property string diskUsed: ""
    property string diskTotal: ""
    property int diskPercent: 0

    property real netPrevRx: 0
    property real netPrevTx: 0
    property real netPrevTime: 0
    property real netRxRate: 0
    property real netTxRate: 0
    property var netRxHistory: []
    property var netTxHistory: []
    property int netHistoryCount: 0
    property real netRxPeak: 1

    readonly property var netTotalHistory: {
        var rx = netRxHistory, tx = netTxHistory;
        var n = Math.min(rx.length, tx.length);
        var out = [];
        for (var i = 0; i < n; i++) out.push(rx[rx.length - n + i] + tx[tx.length - n + i]);
        return out;
    }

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

    // One sample every 5 s, 60 samples = the last five minutes.
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            stat.reload();
            meminfo.reload();
            netdev.reload();
            for (var i = 0; i < tempFiles.instances.length; i++) tempFiles.instances[i].reload();
            root.cpuHistory = root.pushHistory(root.cpuHistory, root.cpuPercent, 60);
            root.cpuHistoryCount = root.cpuHistory.length;
            root.ramHistory = root.pushHistory(root.ramHistory, root.ramPercent, 60);
            root.ramHistoryCount = root.ramHistory.length;
            if (root.cpuTemp > 0) {
                root.tempHistory = root.pushHistory(root.tempHistory, root.cpuTemp, 60);
                root.tempHistoryCount = root.tempHistory.length;
            }
        }
    }

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            var line = text().split("\n")[0];
            var parts = line.trim().split(/\s+/);
            if (parts.length < 5) return;
            var idle = parseInt(parts[4]) + (parseInt(parts[5]) || 0);
            var total = 0;
            for (var i = 1; i < parts.length; i++) total += parseInt(parts[i]) || 0;
            if (root.cpuPrevTotal > 0) {
                var diffIdle = idle - root.cpuPrevIdle;
                var diffTotal = total - root.cpuPrevTotal;
                if (diffTotal > 0) root.cpuPercent = Math.round((1 - diffIdle / diffTotal) * 100);
            }
            root.cpuPrevIdle = idle;
            root.cpuPrevTotal = total;
        }
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            var total = 0, avail = 0;
            var lines = text().split("\n");
            for (var i = 0; i < lines.length; i++) {
                var l = lines[i];
                if (l.startsWith("MemTotal:")) total = parseInt(l.split(/\s+/)[1]) || 0;
                else if (l.startsWith("MemAvailable:")) avail = parseInt(l.split(/\s+/)[1]) || 0;
            }
            if (total <= 0) return;
            var used = total - avail;
            root.ramTotalGb = Math.round(total / 1048576 * 10) / 10;
            root.ramUsedGb = Math.round(used / 1048576 * 10) / 10;
            root.ramPercent = Math.round(used / total * 100);
        }
    }

    FileView {
        id: netdev
        path: "/proc/net/dev"
        onLoaded: {
            var rx = 0, tx = 0;
            var lines = text().split("\n");
            for (var i = 0; i < lines.length; i++) {
                var line = lines[i].trim();
                var idx = line.indexOf(":");
                if (idx < 0) continue;
                var iface = line.substring(0, idx).trim();
                if (iface === "lo" || iface.indexOf("docker") === 0
                    || iface.indexOf("veth") === 0 || iface.indexOf("br-") === 0
                    || iface.indexOf("virbr") === 0 || iface.indexOf("tun") === 0
                    || iface.indexOf("tap") === 0) continue;
                var parts = line.substring(idx + 1).trim().split(/\s+/);
                if (parts.length < 16) continue;
                rx += parseFloat(parts[0]) || 0;
                tx += parseFloat(parts[8]) || 0;
            }
            var now = Date.now() / 1000;
            if (root.netPrevTime > 0 && now > root.netPrevTime) {
                var dt = now - root.netPrevTime;
                var rxR = Math.max(0, (rx - root.netPrevRx) / dt);
                var txR = Math.max(0, (tx - root.netPrevTx) / dt);
                root.netRxRate = rxR;
                root.netTxRate = txR;
                var rxH = root.pushHistory(root.netRxHistory, rxR, 60);
                var txH = root.pushHistory(root.netTxHistory, txR, 60);
                root.netRxHistory = rxH;
                root.netTxHistory = txH;
                root.netHistoryCount = rxH.length;
                var peak = 1;
                for (var j = 0; j < rxH.length; j++) {
                    if (rxH[j] > peak) peak = rxH[j];
                    if (txH[j] > peak) peak = txH[j];
                }
                root.netRxPeak = peak;
            }
            root.netPrevRx = rx;
            root.netPrevTx = tx;
            root.netPrevTime = now;
        }
    }

    // CPU temperature: the hottest ACPI thermal zone. Desktop AMD boards
    // often expose none, so fall back to the CPU hwmon driver, matched by
    // name since hwmon indices aren't stable. Paths are found once at
    // startup; each tick then just re-reads the files.
    property var tempPaths: []

    Process {
        command: ["sh", "-c",
            // Keep only zones that read cleanly: some (e.g. Intel wifi with
            // the radio off) error on every read, which FileView would log.
            "z=$(for f in /sys/class/thermal/thermal_zone*/temp; do cat \"$f\" >/dev/null 2>&1 && echo \"$f\"; done); "
            + "if [ -n \"$z\" ]; then echo \"$z\"; exit 0; fi; "
            + "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name 2>/dev/null) in "
            + "k10temp|zenpower|coretemp) echo $h/temp1_input; exit 0;; esac; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.tempPaths = text.split("\n").filter(p => p !== "")
        }
    }

    Variants {
        id: tempFiles
        model: root.tempPaths

        FileView {
            required property string modelData
            path: modelData
            printErrors: false
            onLoaded: root.updateTemp()
        }
    }

    function updateTemp() {
        var max = NaN;
        for (var i = 0; i < tempFiles.instances.length; i++) {
            var v = parseInt(tempFiles.instances[i].text());
            if (!isNaN(v) && (isNaN(max) || v > max)) max = v;
        }
        if (!isNaN(max)) cpuTemp = Math.round(max / 1000);
    }

    Process {
        id: diskCheck
        command: ["df", "-h", "/"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n");
                if (lines.length < 2) return;
                var parts = lines[1].trim().split(/\s+/);
                if (parts.length < 5) return;
                root.diskTotal = parts[1];
                root.diskUsed = parts[2];
                root.diskPercent = parseInt(parts[4]) || 0;
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: diskCheck.running = true
    }
}
