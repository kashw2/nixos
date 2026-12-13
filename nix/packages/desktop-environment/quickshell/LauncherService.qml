pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// How often and how recently each app was started from the launcher, kept
// across restarts. The launcher ranks equally good matches by frecency().
Singleton {
    id: root

    property var launchStats: ({})

    FileView {
        id: frecencyFile
        path: Quickshell.statePath("launcher-frecency.json")
        printErrors: false
        onLoaded: {
            try {
                root.launchStats = JSON.parse(text()) || ({});
            } catch (e) {
                root.launchStats = ({});
            }
        }
    }

    function noteLaunch(id) {
        if (!id) return;
        var next = {};
        for (var k in root.launchStats) next[k] = root.launchStats[k];
        var prev = next[id] || { n: 0, t: 0 };
        next[id] = { n: prev.n + 1, t: Date.now() };
        root.launchStats = next;
        frecencyFile.setText(JSON.stringify(next));
    }

    function frecency(id) {
        var e = root.launchStats[id];
        if (!e) return 0;
        var days = (Date.now() - e.t) / 86400000;
        return e.n * Math.exp(-days / 14);
    }
}
