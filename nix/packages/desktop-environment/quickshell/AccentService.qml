pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "."

// The accent colour: one picked from the wallpaper, its hue shifted by the
// focused workspace's number. Drives Theme.accent.
Singleton {
    id: root

    readonly property string wallpaperUrl: {
        var p = Quickshell.env("QS_WALLPAPER");
        return p ? "file://" + p : "";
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
        value: root.shiftHue(root.baseAccent, root.accentWorkspace - 1)
    }

    AlbumArtColor {
        source: root.wallpaperUrl
        fallback: "#89b4fa"
        onDominantChanged: root.baseAccent = dominant
    }
}
