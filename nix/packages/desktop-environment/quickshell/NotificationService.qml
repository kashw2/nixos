pragma Singleton

import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import "."

// The notification server, the history the pod's Notifications page
// lists, and the toast. BatteryService's low-battery warnings come through
// here too.
Singleton {
    id: root

    property bool doNotDisturb: false
    property bool toastVisible: false
    // The history entry the toast shows.
    property var toastNotification: null
    property int toastSeq: 0
    // Newest first, capped at 100. Entries copy the notification's fields so
    // they still render after it closes. `notification` is the live
    // Notification while the server tracks it, and null once it has closed
    // (always null for the shell's own battery warnings).
    property var notifHistory: []
    property int notifCount: 0

    function addNotification(appName, summary, body, appIcon, image, desktopEntry, notification) {
        var entry = {
            appName: appName || "Unknown",
            summary: summary || "",
            body: body || "",
            appIcon: appIcon || "",
            image: image || "",
            desktopEntry: desktopEntry || "",
            time: Qt.formatDateTime(new Date(), "h:mm AP"),
            received: Date.now(),
            notification: notification || null
        };
        var list = root.notifHistory.slice();
        list.unshift(entry);
        var trimmed = list.splice(100);
        root.notifHistory = list;
        root.notifCount = list.length;
        // Trimmed entries aged out rather than being closed by the user, so
        // their senders are told the notifications expired.
        root.closeEntries(trimmed, false);
        return entry;
    }

    // Stop tracking the live notifications of entries that have left
    // history, which sends their senders NotificationClosed. Call this only
    // once the entries are out of notifHistory.
    function closeEntries(entries, byUser) {
        for (var i = 0; i < entries.length; i++) {
            var n = entries[i].notification;
            if (!n || !n.tracked) continue;
            if (byUser) n.dismiss();
            else n.expire();
        }
    }

    function clearNotifications() {
        var list = root.notifHistory;
        root.notifHistory = [];
        root.notifCount = 0;
        root.closeEntries(list, true);
    }

    function dismissNotification(index) {
        var list = root.notifHistory.slice();
        var removed = list.splice(index, 1);
        root.notifHistory = list;
        root.notifCount = list.length;
        root.closeEntries(removed, true);
    }

    // A notification closed: through closeEntries, by invoking a
    // non-resident notification's action, or because its sender withdrew
    // it. The object is destroyed after this returns, so any entry still
    // holding it is swapped for a copy without it.
    function notificationClosed(notification) {
        var release = entry => {
            var copy = Object.assign({}, entry, { notification: null });
            // An image-data image is served by the notification itself, so
            // it goes away with it.
            if (copy.image.startsWith("image://qsimage/")) copy.image = "";
            return copy;
        };
        var i = root.notifHistory.findIndex(e => e.notification === notification);
        if (i >= 0) {
            var list = root.notifHistory.slice();
            list[i] = release(list[i]);
            if (root.toastNotification === root.notifHistory[i]) root.toastNotification = list[i];
            root.notifHistory = list;
        }
        if (root.toastNotification && root.toastNotification.notification === notification)
            root.toastNotification = release(root.toastNotification);
    }

    function showToast(entry, ignoreDoNotDisturb) {
        if (root.doNotDisturb && !ignoreDoNotDisturb) return;
        root.toastNotification = entry;
        root.toastVisible = true;
        root.toastSeq++;
        toastTimer.restart();
    }

    function showBatteryNotification(threshold) {
        var summary = "Battery low: " + threshold + "%";
        var body = threshold <= 5
            ? "Plug in immediately — battery critical."
            : threshold <= 10
                ? "Battery very low. Connect a charger soon."
                : "Battery low. Consider plugging in.";
        showToast(addNotification("Battery", summary, body, "battery-low", "", ""), true);
    }

    Connections {
        target: BatteryService
        function onLowBattery(threshold) { root.showBatteryNotification(threshold); }
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        // A notification stays tracked only while it's in history: removing
        // its entry closes it, while the toast timing out leaves it open.
        onNotification: notification => {
            notification.tracked = true;
            notification.closed.connect(() => root.notificationClosed(notification));
            var entry = root.addNotification(notification.appName, notification.summary,
                notification.body, notification.appIcon, notification.image, notification.desktopEntry, notification);
            // Ones carried over a config reload were already shown.
            if (!notification.lastGeneration) root.showToast(entry, false);
        }
    }

    Timer {
        id: toastTimer
        interval: 5000
        onTriggered: root.toastVisible = false
    }
}
