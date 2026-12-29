import Quickshell
import QtQuick
import "."

Item {
    id: root

    // Notifications set these to show the app's desktop entry icon first.
    property string desktopEntryId: ""
    property string desktopAppName: ""
    property string imageSource: ""
    property var iconNames: []
    property string fallbackText: ""
    property int iconSize: 26
    property color fallbackColor: Theme.textDim

    implicitWidth: iconSize
    implicitHeight: iconSize

    readonly property string resolved: {
        var entry = null;
        if (desktopEntryId !== "") entry = DesktopEntries.byId(desktopEntryId);
        if (!entry && desktopAppName !== "") entry = DesktopEntries.heuristicLookup(desktopAppName);
        if (entry && entry.icon !== "") {
            var entryPath = Quickshell.iconPath(entry.icon, true);
            if (entryPath !== "") return entryPath;
        }
        for (var i = 0; i < iconNames.length; i++) {
            var name = iconNames[i];
            if (!name || name === "") continue;
            if (name.startsWith("/")) return "file://" + name;
            if (name.startsWith("file://") || name.startsWith("image://")) return name;
            var path = Quickshell.iconPath(name, true);
            if (path !== "") return path;
        }
        return imageSource;
    }

    Image {
        anchors.fill: parent
        visible: root.resolved !== ""
        source: root.resolved
        sourceSize.width: root.iconSize
        sourceSize.height: root.iconSize
        fillMode: Image.PreserveAspectFit
        smooth: true
        asynchronous: true
    }

    Rectangle {
        anchors.fill: parent
        visible: root.resolved === "" && root.fallbackText !== ""
        radius: Math.max(4, root.iconSize * 0.22)
        color: "transparent"

        Text {
            anchors.centerIn: parent
            text: root.fallbackText
            color: root.fallbackColor
            font.pixelSize: Math.max(9, Math.round(root.iconSize * (root.fallbackText.length > 1 ? 0.38 : 0.52)))
            font.bold: true
        }
    }
}
