import Quickshell
import QtQuick
import QtQuick.Controls
import "."

// The quick panel's Notifications page, opened by Super+N: a title row, a
// round search field and one row per notification. Up and Down move the
// selection, Enter opens it, Delete dismisses it and Escape closes the pod.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 0
    focus: true

    property int selectedIndex: -1
    // The notification the selection sits on, so it follows its entry when
    // the list shifts underneath it.
    property var selectedEntry: null

    readonly property bool shown: Popups.isOpenOn("quick", page.screen) && Popups.quickPage === "notifications"

    readonly property var matches: {
        var list = NotificationService.notifHistory;
        var q = searchField.text.trim().toLowerCase();
        if (q === "") return list;
        var out = [];
        for (var i = 0; i < list.length; i++) {
            var n = list[i];
            if ((n.appName || "").toLowerCase().indexOf(q) !== -1
                || (n.summary || "").toLowerCase().indexOf(q) !== -1
                || (n.body || "").toLowerCase().indexOf(q) !== -1) {
                out.push(n);
            }
        }
        return out;
    }

    Keys.onEscapePressed: Popups.closePopup()

    // Hand keyboard focus to the field so typing goes straight in.
    onActiveFocusChanged: if (activeFocus) searchField.focusInput()

    Component.onCompleted: page.selectNewest()
    onShownChanged: if (page.shown) page.selectNewest()

    // Keep the selection on a real row when the list changes.
    // The selection follows its entry; if the entry is gone it keeps its
    // position, clamped to the list.
    onMatchesChanged: {
        var count = page.matches.length;
        if (count === 0) {
            page.selectedIndex = -1;
            page.selectedEntry = null;
        } else {
            var found = page.selectedEntry === null ? -1 : page.matches.indexOf(page.selectedEntry);
            if (found >= 0) {
                page.selectedIndex = found;
            } else {
                var position = page.selectedIndex;
                if (position < 0) position = 0;
                if (position > count - 1) position = count - 1;
                page.selectedIndex = position;
                page.selectedEntry = page.matches[position];
            }
        }
        Qt.callLater(page.ensureSelectedVisible);
    }

    onSelectedIndexChanged: {
        if (page.selectedIndex >= 0 && page.selectedIndex < page.matches.length) {
            page.selectedEntry = page.matches[page.selectedIndex];
        }
        Qt.callLater(page.ensureSelectedVisible);
    }

    // Re-check the selected row is still in view on every tick.
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        onDateChanged: Qt.callLater(page.ensureSelectedVisible)
    }

    // With no notifications left, clear the query so the next one shows.
    Connections {
        target: NotificationService

        function onNotifCountChanged() {
            if (NotificationService.notifCount === 0) searchField.clear();
        }
    }

    function selectNewest() {
        page.selectedIndex = page.matches.length > 0 ? 0 : -1;
        page.selectedEntry = page.matches.length > 0 ? page.matches[0] : null;
        Qt.callLater(page.ensureSelectedVisible);
    }

    function moveSelection(delta) {
        var count = page.matches.length;
        if (count === 0) return;
        page.selectedIndex = (page.selectedIndex + delta + count) % count;
    }

    function clickRow(index) {
        if (index === page.selectedIndex) page.openSelected();
        else page.selectedIndex = index;
    }

    // Runs the selected notification's default action and closes the pod,
    // but only when the notification had one.
    function openSelected() {
        var row = rowRepeater.itemAt(page.selectedIndex) as NotificationRow;
        if (row && row.invokeDefault()) Popups.closePopup();
    }

    function dismissAt(index) {
        // modelData is a copy, so look the entry up in the history itself.
        var i = NotificationService.notifHistory.indexOf(page.matches[index]);
        if (i >= 0) NotificationService.dismissNotification(i);
    }

    function dismissSelected() {
        if (page.selectedIndex >= 0) page.dismissAt(page.selectedIndex);
    }

    // Scroll the list so the selected row, at its full expanded height, is in view.
    function ensureSelectedVisible() {
        notifColumn.forceLayout();
        var row = rowRepeater.itemAt(page.selectedIndex);
        if (!row) return;
        if (row.y < listView.contentY) {
            listView.contentY = row.y;
        } else if (row.y + row.height > listView.contentY + listView.height) {
            listView.contentY = row.y + row.height - listView.height;
        }
    }

    function ageText(received) {
        var minutes = Math.floor((clock.date.getTime() - received) / 60000);
        if (minutes < 1) return "now";
        if (minutes < 60) return minutes + " min";
        var hours = Math.floor(minutes / 60);
        if (hours < 24) return hours + " h";
        return Math.floor(hours / 24) + " d";
    }

    // The title row is the card's top, where the island row was: the bell,
    // the title and the count on the left, "Clear all" and the clock on the
    // right, then a hairline and the gap down to the field.
    Item {
        width: parent.width
        height: 34

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            BellIcon {
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Notifications"
                color: Theme.text
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }

            Rectangle {
                id: pageBadge
                anchors.verticalCenter: parent.verticalCenter
                height: 16
                width: Math.max(16, pageBadgeText.implicitWidth + 8)
                radius: 8
                color: Theme.accentDanger
                visible: NotificationService.notifCount > 0

                Text {
                    id: pageBadgeText
                    anchors.centerIn: parent
                    text: NotificationService.notifCount > 99 ? "99+" : NotificationService.notifCount
                    color: "#ffffff"
                    font.pixelSize: 10
                    font.bold: true
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 16

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Clear all"
                color: clearHover.containsMouse ? Theme.text : Theme.textDim
                font.pixelSize: Theme.fontLabel
                visible: NotificationService.notifCount > 0

                MouseArea {
                    id: clearHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationService.clearNotifications()
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "h:mm AP").split(" ")[0]
                color: Theme.textDim
                font.pixelSize: Theme.fontBody
            }
        }
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.hairline
    }

    Item {
        width: 1
        height: 15
    }

    SearchField {
        id: searchField
        width: parent.width
        placeholder: "Search notifications"
        captureDelete: true
        iconX: 7
        onAccepted: page.openSelected()
        onDeletePressed: page.dismissSelected()
        onTextChanged: page.selectNewest()
        Keys.onDownPressed: page.moveSelection(1)
        Keys.onUpPressed: page.moveSelection(-1)
    }

    Item {
        width: 1
        height: 12
    }

    Text {
        visible: page.matches.length === 0
        text: NotificationService.notifCount === 0 ? "No notifications" : "No matching notifications"
        color: Theme.iconDim
        font.pixelSize: Theme.fontBody
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 20
        bottomPadding: 20
    }

    // The page may not exceed screen.height - 92 plus the 50 px title band
    // above the field (row 34, hairline 1, gap 15); the field (32) and its
    // gap (12) take 44 of the list's budget.
    Flickable {
        id: listView
        ScrollBar.vertical: ThinScrollBar {}
        visible: page.matches.length > 0
        width: parent.width
        height: Math.min(contentHeight, page.screen.height - 92 - 44)
        contentHeight: notifColumn.implicitHeight
        clip: true

        Column {
            id: notifColumn
            width: parent.width
            spacing: 0

            Repeater {
                id: rowRepeater
                model: page.matches

                NotificationRow {
                    width: notifColumn.width
                    selected: index === page.selectedIndex
                    last: index === page.matches.length - 1
                    age: page.ageText(modelData.received)
                    onClicked: page.clickRow(index)
                    onDismissed: page.dismissAt(index)
                }
            }
        }
    }
}
