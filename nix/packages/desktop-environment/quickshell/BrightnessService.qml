pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Backlight brightness, read from sysfs and set through brightnessctl.
Singleton {
    id: root

    property bool hasBrightness: false
    property int brightnessPercent: 0
    property string backlightDevice: ""
    property int backlightMax: 0

    function setBrightness(pct) {
        brightnessSet.target = pct;
        brightnessSet.running = true;
    }

    // Brightness is read from sysfs. The backlight is the one brightnessctl
    // uses by default, the first entry of /sys/class/backlight in directory
    // order (`ls -U`), found once at startup. Without one nothing below runs.
    Process {
        command: ["ls", "-U", "/sys/class/backlight"]
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (root.backlightDevice === "") root.backlightDevice = data;
            }
        }
    }

    FileView {
        path: root.backlightDevice ? "/sys/class/backlight/" + root.backlightDevice + "/max_brightness" : ""
        onLoaded: root.backlightMax = parseInt(text()) || 0
    }

    FileView {
        id: backlightFile
        path: root.backlightMax > 0 ? "/sys/class/backlight/" + root.backlightDevice + "/brightness" : ""
        onLoaded: {
            var raw = parseInt(text());
            if (isNaN(raw)) return;
            // Rounded in single precision like brightnessctl, so a half-way
            // value gives the same percentage as `brightnessctl -m`.
            var pct = Math.round(Math.fround(Math.fround(raw / root.backlightMax) * 100));
            if (pct !== root.brightnessPercent) root.brightnessPercent = pct;
            root.hasBrightness = true;
        }
        onLoadFailed: root.hasBrightness = false
    }

    // Setting still goes through brightnessctl, which falls back to logind
    // when the sysfs file isn't writable.
    Process {
        id: brightnessSet
        property int target: 0
        command: ["brightnessctl", "--class=backlight", "--device=" + root.backlightDevice, "set", target + "%"]
        onRunningChanged: {
            if (!running) backlightFile.reload();
        }
    }

    // sysfs attributes don't send inotify events, so poll. It's one small
    // read, cheap enough to do every second so brightness keys show up fast.
    Timer {
        interval: 1000
        running: root.hasBrightness
        repeat: true
        onTriggered: backlightFile.reload()
    }
}
