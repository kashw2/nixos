pragma Singleton

import Quickshell
import Quickshell.Services.Mpris
import QtQuick
import "."

// The MPRIS player the island and media popup show, its progress,
// and an accent colour picked from its track art.
Singleton {
    id: root

    // MPRIS: set by clicking a source chip in MediaPage; cleared when that player goes away.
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

    function fmtTime(seconds) {
        if (!seconds || seconds < 0 || isNaN(seconds)) return "0:00";
        var m = Math.floor(seconds / 60);
        var s = Math.floor(seconds % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    property color mediaAccent: Theme.accent

    // Bindings only see the position advance when positionChanged fires. It
    // can't advance while paused, and seeks emit positionChanged themselves.
    Timer {
        interval: 1000
        running: root.mprisPlayer !== null && root.mprisPlayer.isPlaying
        repeat: true
        onTriggered: if (root.mprisPlayer) root.mprisPlayer.positionChanged()
    }

    AlbumArtColor {
        source: root.mprisPlayer && root.mprisPlayer.trackArtUrl !== "" ? root.mprisPlayer.trackArtUrl : ""
        onDominantChanged: root.mediaAccent = dominant
    }
}
