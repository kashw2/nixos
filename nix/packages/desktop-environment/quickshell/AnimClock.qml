pragma Singleton

import Quickshell
import QtQuick

// Shared animation clock for animated icons: the bar's weather, media and
// idle icons, plus the weather popup and launcher cards. `time` counts
// seconds in 20 Hz steps.
Singleton {
    id: root

    property real time: 0

    Timer {
        interval: 50
        running: true
        repeat: true
        onTriggered: root.time += 0.05
    }
}
