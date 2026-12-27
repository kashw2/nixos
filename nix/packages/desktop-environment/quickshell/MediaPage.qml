import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Layouts
import "."

// The quick panel's Media page: the playing track, the scrubber, the
// transport controls and, with two or more players, a player switcher.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 12
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    function fmtTime(seconds) {
        if (!seconds || seconds < 0 || isNaN(seconds)) return "0:00";
        var m = Math.floor(seconds / 60);
        var s = Math.floor(seconds % 60);
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    readonly property var player: MediaService.mprisPlayer
    readonly property bool hasPlayer: player !== null
    readonly property bool isPlaying: hasPlayer && player.isPlaying
    readonly property var allPlayers: Mpris.players ? Mpris.players.values : []

    // Re-poll position 5x/sec while the page is shown so the scrubber animates smoothly.
    Timer {
        interval: 200
        running: page.visible && page.isPlaying
        repeat: true
        onTriggered: if (page.player) page.player.positionChanged()
    }

    PageHeader { title: "Media" }

    // Empty state
    Text {
        visible: !page.hasPlayer
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: "No media playing"
        color: Theme.textDim
        font.pixelSize: Theme.fontBody
    }

    // Now-playing card
    RowLayout {
        visible: page.hasPlayer
        width: parent.width
        spacing: 12

        // Album art (or fallback glyph)
        Rectangle {
            Layout.preferredWidth: 96
            Layout.preferredHeight: 96
            radius: 14
            color: "transparent"
            border.width: 1
            border.color: Theme.controlOutline
            clip: true

            Image {
                anchors.fill: parent
                visible: page.player && page.player.trackArtUrl !== ""
                source: page.player ? page.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }

            MediaPlayerIcon {
                anchors.centerIn: parent
                visible: !page.player || page.player.trackArtUrl === ""
                iconSize: 48
                iconType: !page.hasPlayer ? "stopped"
                    : page.isPlaying ? "playing" : "paused"
                iconColor: Theme.iconDim
                animTime: page.player ? Date.now() / 250 : 0
            }
        }

        // Track metadata
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                Layout.fillWidth: true
                visible: page.hasPlayer
                text: page.player ? page.player.identity : ""
                color: Theme.textDim
                font.pixelSize: Theme.fontCaption
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: page.player && page.player.trackTitle !== "" ? page.player.trackTitle : "Unknown title"
                color: Theme.text
                font.pixelSize: 14
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: page.player && page.player.trackArtist !== ""
                text: page.player ? page.player.trackArtist : ""
                color: Theme.textDim
                font.pixelSize: Theme.fontBody
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: page.player && page.player.trackAlbum !== ""
                text: page.player ? page.player.trackAlbum : ""
                color: Theme.textDim
                font.pixelSize: Theme.fontLabel
                elide: Text.ElideRight
            }
        }
    }

    // Scrubber
    RowLayout {
        visible: page.hasPlayer
        width: parent.width
        spacing: 8

        Text {
            text: page.player ? page.fmtTime(page.player.position) : "0:00"
            color: Theme.textDim
            font.pixelSize: Theme.fontCaption
            Layout.preferredWidth: 36
            horizontalAlignment: Text.AlignRight
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            height: 6
            radius: 3
            color: Qt.rgba(1, 1, 1, 0.14)

            readonly property real progress: {
                if (!page.player) return 0;
                if (!page.player.length || page.player.length <= 0) return 0;
                return Math.max(0, Math.min(1, page.player.position / page.player.length));
            }

            Rectangle {
                width: parent.width * parent.progress
                height: parent.height
                radius: 3
                color: MediaService.mediaAccent

                Behavior on color { ColorAnimation { duration: 320 } }
            }

            Rectangle {
                x: parent.width * parent.progress - 6
                y: -3
                width: 12
                height: 12
                radius: 6
                color: MediaService.mediaAccent
                visible: page.player && page.player.canSeek

                Behavior on color { ColorAnimation { duration: 320 } }
            }

            MouseArea {
                anchors.fill: parent
                anchors.topMargin: -8
                anchors.bottomMargin: -8
                cursorShape: page.player && page.player.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                enabled: page.player && page.player.canSeek
                onClicked: function(mouse) {
                    if (!page.player || !page.player.length) return;
                    var frac = Math.max(0, Math.min(1, mouse.x / width));
                    page.player.position = frac * page.player.length;
                }
            }
        }

        Text {
            text: page.player ? page.fmtTime(page.player.length) : "0:00"
            color: Theme.textDim
            font.pixelSize: Theme.fontCaption
            Layout.preferredWidth: 36
        }
    }

    // Transport controls
    Row {
        visible: page.hasPlayer
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 12

        Rectangle {
            id: prevButton
            width: 44
            height: 36
            radius: 10
            enabled: page.player && page.player.canGoPrevious
            opacity: enabled ? 1.0 : 0.4
            color: "transparent"
            border.width: 1
            border.color: prevHover.containsMouse ? Theme.controlOutlineHover : Theme.controlOutline

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Canvas {
                anchors.centerIn: parent
                width: 14
                height: 14
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = Theme.text;
                    ctx.beginPath();
                    ctx.moveTo(11, 2);
                    ctx.lineTo(11, 12);
                    ctx.lineTo(5, 7);
                    ctx.closePath();
                    ctx.fill();
                    ctx.fillRect(3, 2, 1.5, 10);
                }
            }

            MouseArea {
                id: prevHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (page.player) page.player.previous()
            }
        }

        Rectangle {
            id: playButton
            width: 64
            height: 36
            radius: 10
            enabled: page.player !== null && page.player.canTogglePlaying
            opacity: enabled ? 1.0 : 0.4
            color: Theme.accent

            Canvas {
                anchors.centerIn: parent
                width: 16
                height: 16
                property bool playing: page.isPlaying
                onPlayingChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = Theme.textOnAccent;
                    if (playing) {
                        ctx.fillRect(3, 2, 3, 12);
                        ctx.fillRect(10, 2, 3, 12);
                    } else {
                        ctx.beginPath();
                        ctx.moveTo(4, 2);
                        ctx.lineTo(14, 8);
                        ctx.lineTo(4, 14);
                        ctx.closePath();
                        ctx.fill();
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (page.player) page.player.togglePlaying()
            }
        }

        Rectangle {
            id: nextButton
            width: 44
            height: 36
            radius: 10
            enabled: page.player && page.player.canGoNext
            opacity: enabled ? 1.0 : 0.4
            color: "transparent"
            border.width: 1
            border.color: nextHover.containsMouse ? Theme.controlOutlineHover : Theme.controlOutline

            Behavior on color { ColorAnimation { duration: Theme.animFast } }

            Canvas {
                anchors.centerIn: parent
                width: 14
                height: 14
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = Theme.text;
                    ctx.beginPath();
                    ctx.moveTo(3, 2);
                    ctx.lineTo(3, 12);
                    ctx.lineTo(9, 7);
                    ctx.closePath();
                    ctx.fill();
                    ctx.fillRect(9.5, 2, 1.5, 10);
                }
            }

            MouseArea {
                id: nextHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (page.player) page.player.next()
            }
        }
    }

    // Source switcher: visible only when 2+ players are present
    Item {
        width: parent.width
        height: sourceFlow.implicitHeight
        visible: page.allPlayers.length > 1

        Flow {
            id: sourceFlow
            width: parent.width
            spacing: 6

            Repeater {
                model: page.allPlayers

                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool isActive: page.player && page.player.dbusName === chip.modelData.dbusName

                    implicitWidth: chipLabel.implicitWidth + 16
                    implicitHeight: 24
                    radius: 10
                    color: "transparent"
                    border.width: 1
                    border.color: chip.isActive ? MediaService.mediaAccent : Theme.controlOutline

                    Text {
                        id: chipLabel
                        anchors.centerIn: parent
                        text: chip.modelData.identity !== "" ? chip.modelData.identity : "Player"
                        color: chip.isActive ? Theme.text : Theme.textDim
                        font.pixelSize: Theme.fontLabel
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.preferredMprisPlayerDbusName = chip.modelData.dbusName
                    }
                }
            }
        }
    }
}
