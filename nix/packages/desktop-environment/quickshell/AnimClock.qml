pragma Singleton

import Quickshell
import QtQuick

// Shared animation clock for animated icons: the island's weather, media and
// idle icons, plus the weather popup and launcher cards. `time` counts
// seconds in 20 Hz steps, but only while an AnimClockUser is active, so
// nothing repaints while no visible icon is animating.
Singleton {
    id: root

    property real time: 0
    // Active AnimClockUsers; only AnimClockUser changes this.
    property int users: 0

    Timer {
        interval: 50
        running: root.users > 0
        repeat: true
        onTriggered: root.time += 0.05
    }
}
