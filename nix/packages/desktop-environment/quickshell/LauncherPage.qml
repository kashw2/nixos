import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

// The quick panel's Launcher page: a search field over a single list of
// calculator results, applications, tmux sessions, folders and files. The
// title row and the field are the top of the page; Up/Down move the
// selection, Enter opens it.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 0
    focus: true

    // Hand keyboard focus to the search field so typing goes straight in.
    onActiveFocusChanged: if (activeFocus) searchField.focusInput()
    Component.onCompleted: searchField.focusInput()

    Keys.onEscapePressed: Popups.closePopup()

    readonly property string searchText: searchField.text
    readonly property var allEntries: DesktopEntries.applications.values
    readonly property string homeDir: Quickshell.env("HOME") || ""

    readonly property var appMatches: {
        if (searchText === "") return [];
        var entries = allEntries.filter(function(e) { return !e.noDisplay; });
        var q = searchText.toLowerCase();
        var scored = [];
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            var name = (e.name || "").toLowerCase();
            var generic = (e.genericName || "").toLowerCase();
            var comment = (e.comment || "").toLowerCase();
            var score = -1;
            if (name.indexOf(q) === 0) score = 0;
            else if (name.indexOf(q) !== -1) score = 1;
            else if (generic.indexOf(q) !== -1) score = 2;
            else if (comment.indexOf(q) !== -1) score = 3;
            if (score >= 0) scored.push({ entry: e, score: score });
        }
        scored.sort(function(a, b) {
            if (a.score !== b.score) return a.score - b.score;
            var fa = LauncherService.frecency(a.entry.id);
            var fb = LauncherService.frecency(b.entry.id);
            if (fa !== fb) return fb - fa;
            return a.entry.name.localeCompare(b.entry.name);
        });
        return scored.map(function(s) { return s.entry; });
    }

    property var fileMatches: []
    property var dirMatches: []
    property var sessions: []
    property var sessionWindows: ({})

    readonly property var calcMatches: {
        var q = searchText.trim();
        if (q.length < 3) return [];
        if (!/^[0-9+\-*\/%^(). ]+$/.test(q)) return [];
        if (!/[+\-*\/%^]/.test(q)) return [];
        try {
            var v = evalExpression(q);
            if (!isFinite(v)) return [];
            return [{ type: "calc", expr: q, result: formatNumber(v) }];
        } catch (err) {
            return [];
        }
    }

    readonly property var sessionMatches: {
        if (searchText === "") return [];
        var q = searchText.toLowerCase();
        return sessions.filter(function(s) {
            if (s.name.toLowerCase().indexOf(q) !== -1) return true;
            if (s.path.toLowerCase().indexOf(q) !== -1) return true;
            var windowList = sessionWindows[s.name] || [];
            for (var i = 0; i < windowList.length; i++) {
                if (windowList[i].name.toLowerCase().indexOf(q) !== -1) return true;
            }
            return false;
        });
    }

    function escapeHtml(s) {
        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    function accentHex() {
        var c = Theme.accent;
        function h(v) {
            var s = Math.round(v * 255).toString(16);
            return s.length < 2 ? "0" + s : s;
        }
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }

    function highlightMatch(text, query) {
        var t = String(text);
        if (!query) return page.escapeHtml(t);

        var lt = t.toLowerCase();
        var lq = query.toLowerCase();
        var open = "<font color=\"" + page.accentHex() + "\">";
        var close = "</font>";

        var idx = lt.indexOf(lq);
        if (idx >= 0) {
            return page.escapeHtml(t.substring(0, idx))
                + open + page.escapeHtml(t.substring(idx, idx + lq.length)) + close
                + page.escapeHtml(t.substring(idx + lq.length));
        }

        var out = "";
        var qi = 0;
        for (var i = 0; i < t.length; i++) {
            if (qi < lq.length && lt.charAt(i) === lq.charAt(qi)) {
                out += open + page.escapeHtml(t.charAt(i)) + close;
                qi++;
            } else {
                out += page.escapeHtml(t.charAt(i));
            }
        }
        return qi === lq.length ? out : page.escapeHtml(t);
    }

    readonly property var rows: {
        var out = [];
        var groups = [
            { label: "Calculator", items: calcMatches },
            { label: "Applications", items: appMatches.map(function(e) { return { type: "app", entry: e }; }) },
            { label: "Sessions", items: sessionMatches },
            { label: "Folders", items: dirMatches },
            { label: "Files", items: fileMatches }
        ];
        for (var g = 0; g < groups.length; g++) {
            var items = groups[g].items;
            if (items.length === 0) continue;
            out.push({ type: "header", label: groups[g].label, count: items.length });
            for (var i = 0; i < items.length; i++) out.push(items[i]);
        }
        return out;
    }

    readonly property var selectable: {
        var out = [];
        for (var i = 0; i < rows.length; i++) if (rows[i].type !== "header") out.push(i);
        return out;
    }

    property int selectedRow: -1
    readonly property var selected: selectedRow >= 0 && selectedRow < rows.length ? rows[selectedRow] : null

    function evalExpression(src) {
        var i = 0;
        function skip() { while (i < src.length && src.charAt(i) === " ") i++; }
        function primary() {
            skip();
            if (src.charAt(i) === "(") {
                i++;
                var inner = sum();
                skip();
                if (src.charAt(i) !== ")") throw new Error("unbalanced");
                i++;
                return inner;
            }
            var start = i;
            while (i < src.length && "0123456789.".indexOf(src.charAt(i)) !== -1) i++;
            if (i === start) throw new Error("number expected");
            var n = parseFloat(src.substring(start, i));
            if (isNaN(n)) throw new Error("bad number");
            return n;
        }
        function power() {
            var base = primary();
            skip();
            if (src.charAt(i) === "^") { i++; return Math.pow(base, unary()); }
            return base;
        }
        function unary() {
            skip();
            if (src.charAt(i) === "-") { i++; return -unary(); }
            if (src.charAt(i) === "+") { i++; return unary(); }
            return power();
        }
        function product() {
            var v = unary();
            for (;;) {
                skip();
                var c = src.charAt(i);
                if (c === "*") { i++; v *= unary(); }
                else if (c === "/") { i++; v /= unary(); }
                else if (c === "%") { i++; v %= unary(); }
                else return v;
            }
        }
        function sum() {
            var v = product();
            for (;;) {
                skip();
                var c = src.charAt(i);
                if (c === "+") { i++; v += product(); }
                else if (c === "-") { i++; v -= product(); }
                else return v;
            }
        }
        var result = sum();
        skip();
        if (i !== src.length) throw new Error("trailing input");
        return result;
    }

    function formatNumber(v) {
        var rounded = parseFloat(v.toFixed(10));
        return String(rounded);
    }

    function shortenPath(p) {
        if (homeDir !== "" && p.indexOf(homeDir) === 0) return "~" + p.substring(homeDir.length);
        return p;
    }

    function rowIconNames(row) {
        if (!row) return [];
        if (row.type === "app") return [row.entry.icon || "", "application-x-executable"];
        if (row.type === "file") return ["text-x-generic", "text-plain", "unknown"];
        if (row.type === "dir") return ["folder", "inode-directory"];
        if (row.type === "session") return ["utilities-terminal", "terminal"];
        if (row.type === "calc") return ["accessories-calculator", "gnome-calculator", "calc"];
        return [];
    }

    function rowIconFallback(row) {
        if (!row) return "";
        if (row.type === "app") return (row.entry.name || "?").charAt(0).toUpperCase();
        if (row.type === "calc") return "=";
        if (row.type === "dir") return "/";
        if (row.type === "session") return ">_";
        if (row.type === "file") {
            var dot = row.name.lastIndexOf(".");
            var ext = dot > 0 ? row.name.substring(dot + 1) : "";
            return ext !== "" && ext.length <= 4 ? ext.toUpperCase() : "F";
        }
        return "";
    }

    function rowTitle(row) {
        if (!row) return "";
        if (row.type === "app") return row.entry.name || "";
        if (row.type === "file" || row.type === "dir" || row.type === "session") return row.name;
        if (row.type === "calc") return row.result;
        return "";
    }

    function rowSubtitle(row) {
        if (!row) return "";
        if (row.type === "app") return row.entry.genericName || row.entry.comment || "";
        if (row.type === "file") return row.dir;
        if (row.type === "dir") return row.parent;
        if (row.type === "session") {
            return row.windows + (row.windows === 1 ? " window" : " windows")
                + (row.attached ? "  ·  attached" : "")
                + "  ·  " + shortenPath(row.path);
        }
        if (row.type === "calc") return row.expr;
        return "";
    }

    function rowKind(row) {
        if (!row) return "";
        if (row.type === "app") return "app";
        if (row.type === "file") return "file";
        if (row.type === "dir") return "folder";
        if (row.type === "session") return "tmux";
        if (row.type === "calc") return "calc";
        return "";
    }

    function moveSelection(delta) {
        var list = selectable;
        if (list.length === 0) return;
        var at = list.indexOf(selectedRow);
        if (at === -1) { selectedRow = list[0]; return; }
        selectedRow = list[(at + delta + list.length) % list.length];
    }

    function activateSelected() {
        var row = selected;
        if (!row) return;
        if (row.type === "app") {
            LauncherService.noteLaunch(row.entry.id);
            row.entry.execute();
        } else if (row.type === "file") {
            Quickshell.execDetached(["kitty", "nvim", "--", row.path]);
        } else if (row.type === "dir") {
            Quickshell.execDetached(["nautilus", "--", row.path]);
        } else if (row.type === "session") {
            Quickshell.execDetached(["kitty", "tmux", "new-session", "-A", "-s", row.name]);
        } else if (row.type === "calc") {
            Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", row.result]);
        }
        Popups.closePopup();
    }

    // Setting running = false only SIGTERMs the script, and Quickshell
    // still hands what it printed before dying to onStreamFinished. Mark
    // that output stale so an old query can't refill the lists; a Process
    // runs one script at a time, so its next stream is the stopped one.
    property bool fileSearchStale: false

    function stopFileSearch() {
        if (fileSearch.running) fileSearchStale = true;
        fileSearch.running = false;
    }

    // Stop the search as soon as the page stops being shown: the page lives
    // on through the close animation, and destroying a running Process
    // SIGKILLs search.sh, skipping its TERM trap and orphaning its fd.
    readonly property bool shown: Popups.isOpenOn("quick", page.screen) && Popups.quickPage === "launcher"
    onShownChanged: if (!page.shown) { fileDebounce.stop(); page.stopFileSearch(); }

    Timer {
        id: fileDebounce
        interval: 220
        onTriggered: {
            page.stopFileSearch();
            fileSearch.running = true;
        }
    }

    onSearchTextChanged: {
        if (searchText.length < 2) {
            fileDebounce.stop();
            stopFileSearch();
            fileMatches = [];
            dirMatches = [];
            sessions = [];
            sessionWindows = ({});
        } else {
            fileDebounce.restart();
        }
    }

    onRowsChanged: {
        var list = selectable;
        if (list.length === 0) selectedRow = -1;
        else if (list.indexOf(selectedRow) === -1) selectedRow = list[0];
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Process {
        id: fileSearch
        command: ["sh", Quickshell.shellPath("search.sh"), page.searchText]
        stdout: StdioCollector {
            onStreamFinished: {
                if (page.fileSearchStale) {
                    page.fileSearchStale = false;
                    return;
                }
                var lines = text.split("\n");
                var files = [];
                var dirs = [];
                var sess = [];
                var wins = {};
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i] === "") continue;
                    var f = lines[i].split("|");
                    var kind = f[0];
                    if (kind === "F" && f.length >= 4) {
                        var fpath = f.slice(3).join("|");
                        var fslash = fpath.lastIndexOf("/");
                        files.push({
                            type: "file",
                            path: fpath,
                            name: fslash === -1 ? fpath : fpath.substring(fslash + 1),
                            dir: page.shortenPath(fslash === -1 ? "" : fpath.substring(0, fslash)),
                            size: f[1],
                            mtime: f[2]
                        });
                    } else if (kind === "D" && f.length >= 4) {
                        var dpath = f.slice(3).join("|");
                        var dslash = dpath.lastIndexOf("/");
                        dirs.push({
                            type: "dir",
                            path: dpath,
                            name: dslash === -1 ? dpath : dpath.substring(dslash + 1),
                            parent: page.shortenPath(dslash === -1 ? "" : dpath.substring(0, dslash)),
                            mtime: f[2]
                        });
                    } else if (kind === "S" && f.length >= 6) {
                        sess.push({
                            type: "session",
                            name: f[1],
                            windows: parseInt(f[2], 10),
                            attached: f[3] === "1",
                            path: f.slice(4, f.length - 1).join("|"),
                            activity: f[f.length - 1]
                        });
                    } else if (kind === "W" && f.length >= 5) {
                        if (!wins[f[1]]) wins[f[1]] = [];
                        wins[f[1]].push({
                            index: f[2],
                            name: f.slice(3, f.length - 1).join("|"),
                            active: f[f.length - 1] === "1"
                        });
                    }
                }
                page.fileMatches = files;
                page.dirMatches = dirs;
                page.sessions = sess;
                page.sessionWindows = wins;
            }
        }
    }

    // The title row and the field are the top of the page: the magnifier and
    // the title on the left, the clock on the right, then a hairline and the
    // gap down to the field.
    Item {
        width: parent.width
        height: 34

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            SearchIcon {
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Search"
                color: Theme.text
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 16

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
        placeholder: "Search apps, files and sessions"
        iconX: 11
        onAccepted: page.activateSelected()
        Keys.onEscapePressed: Popups.closePopup()
        Keys.onDownPressed: page.moveSelection(1)
        Keys.onUpPressed: page.moveSelection(-1)
    }

    Item {
        visible: page.searchText !== ""
        width: 1
        height: 12
    }

    Text {
        visible: page.searchText !== "" && page.rows.length === 0
        width: parent.width
        topPadding: 12
        bottomPadding: 12
        horizontalAlignment: Text.AlignHCenter
        text: "No matches"
        color: Theme.iconDim
        font.pixelSize: Theme.fontBody
    }

    ListView {
        id: resultList
        width: parent.width
        // Whatever is left under the pod's height budget after the field
        // (32) and its gap (12); a longer list scrolls inside this.
        height: Math.max(0, Math.min(contentHeight, page.screen.height - 92 - 44))
        clip: true
        model: page.rows
        currentIndex: page.selectedRow
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        spacing: 0
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ThinScrollBar {}

        delegate: Item {
            id: resultRow
            required property int index
            required property var modelData
            readonly property bool isHeader: modelData.type === "header"
            readonly property bool isSelected: index === page.selectedRow
            width: ListView.view.width
            height: resultRow.isHeader ? (resultRow.index === 0 ? 24 : 32) : 34

            Rectangle {
                visible: resultRow.isHeader && resultRow.index > 0
                x: 0
                y: 4
                width: parent.width
                height: 1
                color: Theme.hairline
            }

            Text {
                visible: resultRow.isHeader
                x: 8
                y: parent.height - 24
                height: 24
                verticalAlignment: Text.AlignVCenter
                text: resultRow.isHeader ? resultRow.modelData.label : ""
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
            }

            Rectangle {
                visible: !resultRow.isHeader
                anchors.fill: parent
                radius: 10
                color: resultRow.isSelected ? Theme.accent : "transparent"
                border.width: !resultRow.isSelected && rowHover.containsMouse ? 1 : 0
                border.color: Theme.controlOutline

                Behavior on color { ColorAnimation { duration: 100 } }

                ResultIcon {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: 20
                    width: 20
                    height: 20
                    iconNames: resultRow.isHeader ? [] : page.rowIconNames(resultRow.modelData)
                    fallbackText: resultRow.isHeader ? "" : page.rowIconFallback(resultRow.modelData)
                    fallbackColor: resultRow.isSelected ? Theme.textOnAccent : Theme.textDim
                }

                Text {
                    id: titleText
                    x: 40
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 40 - 56 - 48)
                    text: resultRow.isHeader
                        ? ""
                        : page.highlightMatch(page.rowTitle(resultRow.modelData), resultRow.isSelected ? "" : page.searchText)
                    textFormat: Text.StyledText
                    color: resultRow.isSelected ? Theme.textOnAccent : Theme.text
                    font.pixelSize: Theme.fontBody
                    elide: Text.ElideRight
                }

                Text {
                    id: subtitleText
                    x: 40 + titleText.width + 12
                    anchors.baseline: titleText.baseline
                    width: Math.max(0, parent.width - 56 - x)
                    text: resultRow.isHeader ? "" : page.rowSubtitle(resultRow.modelData)
                    color: resultRow.isSelected
                        ? Qt.rgba(Theme.textOnAccent.r, Theme.textOnAccent.g, Theme.textOnAccent.b, 0.7)
                        : Theme.textDim
                    font.pixelSize: Theme.fontLabel
                    elide: resultRow.modelData.type === "file" || resultRow.modelData.type === "dir" ? Text.ElideLeft : Text.ElideRight
                }

                Text {
                    x: parent.width - 8 - implicitWidth
                    anchors.baseline: titleText.baseline
                    text: resultRow.isHeader ? "" : page.rowKind(resultRow.modelData)
                    color: resultRow.isSelected
                        ? Qt.rgba(Theme.textOnAccent.r, Theme.textOnAccent.g, Theme.textOnAccent.b, 0.45)
                        : Theme.iconDim
                    font.pixelSize: Theme.fontCaption
                }

                MouseArea {
                    id: rowHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: page.selectedRow = resultRow.index
                    onClicked: {
                        page.selectedRow = resultRow.index;
                        page.activateSelected();
                    }
                }
            }
        }
    }

}
