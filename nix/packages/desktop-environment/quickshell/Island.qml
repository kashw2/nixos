import Quickshell
import Quickshell.Networking
import Quickshell.Widgets
import Quickshell.Wayland
import QtQuick
import "."

// The tide-pool island: a black capsule hanging from the top centre of each
// screen. Highest priority first, it shows the notification toast, the volume
// or brightness level for 2s after it changes, the playing track, or the idle
// row of workspace dots, clock and status icons. Clicking it opens or closes
// the quick-settings pod and scrolling over it changes the volume.
//
// The pod grows out of this capsule: its one black shape starts on the
// capsule's live width (capsuleWidth) and corners, grows to the 440-wide card
// and on close shrinks back onto it (BasePopup). The capsule keeps its mode's
// width and row the whole time. While the shape is under 48 tall it leaves the
// capsule's straight part unpainted, so this row shows through it on the
// open's first frames and the close's last ones; taller, the shape covers it.
// The toast, OSD and playing modes are at most 440 wide and the idle row far
// narrower, so the shape always covers the capsule. Only items animate: this
// window stays 40 tall.
Variants {
    id: root

    model: Quickshell.screens

    PanelWindow {
        id: islandWindow
        required property var modelData
        screen: modelData

        // One binding over live state, so when a toast or the volume state
        // ends the capsule returns to whatever is true now.
        readonly property string mode: {
            if (NotificationService.toastVisible && NotificationService.toastNotification !== null) return "notification";
            if (islandWindow.osdShown) return "osd";
            if (MediaService.mprisPlayer !== null && MediaService.mprisPlayer.isPlaying) return "playing";
            return "idle";
        }

        // The volume or brightness state. It arms 1.5s after start, so the
        // values loading at startup don't show it.
        property bool osdArmed: false
        property string osdKind: "volume"
        property bool osdShown: false
        readonly property int osdPercent: osdKind === "volume"
            ? AudioService.volumePercent
            : BrightnessService.brightnessPercent

        // The toast's live Notification while it's still open, as a sender
        // can replace its contents in place, else its history entry.
        readonly property var toastContent: NotificationService.toastNotification !== null
            ? (NotificationService.toastNotification.notification || NotificationService.toastNotification)
            : null

        // The pod's shape starts on this width and lands back on it.
        readonly property real capsuleWidth: capsule.width

        function showOsd(kind) {
            if (!islandWindow.osdArmed) return;
            islandWindow.osdKind = kind;
            islandWindow.osdShown = true;
            osdTimer.restart();
        }

        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: 40
        color: "transparent"
        // Not "quickshell", so the blur layer rule can't match: the opaque capsule needs no blur, and it re-ran on every animation frame.
        WlrLayershell.namespace: "island"
        mask: Region { item: capsule }

        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }

        Timer {
            interval: 1500
            running: true
            onTriggered: islandWindow.osdArmed = true
        }

        Timer {
            id: osdTimer
            interval: 2000
            onTriggered: islandWindow.osdShown = false
        }

        Connections {
            target: AudioService
            function onVolumePercentChanged() { islandWindow.showOsd("volume"); }
            function onVolumeMutedChanged() { islandWindow.showOsd("volume"); }
        }

        Connections {
            target: BrightnessService
            function onBrightnessPercentChanged() { islandWindow.showOsd("brightness"); }
        }

        Rectangle {
            id: capsule
            // Centred by hand on a whole pixel, with the same Math.round as
            // the pod's shape that starts on it, so the two match exactly and
            // the row stays sharp: a fractional x softens the clock and icons.
            x: Math.round((parent.width - capsule.width) / 2)
            y: 0
            height: 34
            // One binding over the mode, so the width is always the current
            // mode's, even when the idle row relayouts in the same tick (the
            // first toast also shows the bell).
            width: {
                if (islandWindow.mode === "notification") return 420;
                if (islandWindow.mode === "osd") return 280;
                if (islandWindow.mode === "playing") return Math.min(440, playingRow.implicitWidth + 28);
                return idleRow.implicitWidth + 28;
            }
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: 14
            bottomRightRadius: 14
            color: Theme.islandBg
            // A new row shows at once, so it's clipped while the width is
            // still animating towards it.
            clip: true

            Behavior on width {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            // Below the rows, so the dots and the media links get their own
            // clicks and the dots their own scrolling.
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Popups.togglePopup("quick", islandWindow.modelData)
                // Not while the pod is open on this screen: the volume level
                // would show on the capsule under the card.
                onWheel: event => {
                    if (Popups.isOpenOn("quick", islandWindow.modelData)) return;
                    AudioService.setVolume(Math.max(0, Math.min(100,
                        AudioService.volumePercent + (event.angleDelta.y > 0 ? 5 : -5))));
                }
            }

            Row {
                id: idleRow
                anchors.centerIn: parent
                spacing: 10
                visible: islandWindow.mode === "idle"

                WorkspaceDots {
                    anchors.verticalCenter: parent.verticalCenter
                }

                // A paused player, so its controls stay one click away.
                MediaPlayerIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: MediaService.mprisPlayer !== null && !MediaService.mprisPlayer.isPlaying
                    iconSize: 14
                    iconType: "paused"
                    iconColor: MediaService.mediaAccent

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Popups.toggleQuickPage("media", islandWindow.modelData)
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(clock.date, "h:mm AP").split(" ")[0]
                    color: Theme.text
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                }

                BellOffIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: NotificationService.doNotDisturb
                }

                // The bell and its unread badge. The slot is wide enough for
                // the badge, so the badge never covers the next icon.
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !NotificationService.doNotDisturb && NotificationService.notifCount > 0
                    width: notifBadge.x + notifBadge.width
                    height: 16

                    BellIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        count: NotificationService.notifCount
                    }

                    Rectangle {
                        id: notifBadge
                        x: 12
                        y: -2
                        width: Math.max(12, badgeText.implicitWidth + 4)
                        height: 12
                        radius: 6
                        color: Theme.accentDanger

                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: NotificationService.notifCount > 99 ? "99+" : NotificationService.notifCount
                            color: "#ffffff"
                            font.pixelSize: 8
                            font.bold: true
                        }
                    }
                }

                WifiIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !NetworkService.ethernetConnected
                    wifiEnabled: Networking.wifiEnabled
                }

                EthernetIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: NetworkService.ethernetConnected
                    active: Networking.wifiEnabled
                }

                BatteryIcon {
                    id: batteryIcon
                    anchors.verticalCenter: parent.verticalCenter
                    visible: BatteryService.available
                    percent: BatteryService.percent
                    charging: BatteryService.charging

                    // Hover only: a click falls through and opens the panel.
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        onEntered: {
                            Popups.batteryHovered = true;
                            Popups.batteryHoveredScreen = islandWindow.modelData;
                            var pos = batteryIcon.mapToItem(null, 0, 0);
                            Popups.batteryIconX = pos.x;
                            Popups.batteryIconWidth = batteryIcon.width;
                        }
                        onExited: Popups.batteryHovered = false
                    }
                }
            }

            Row {
                id: playingRow
                anchors.centerIn: parent
                spacing: 10
                visible: islandWindow.mode === "playing"

                WorkspaceDots {
                    id: playingDots
                    anchors.verticalCenter: parent.verticalCenter
                }

                // The art and title open the panel on its Media page.
                MouseArea {
                    anchors.verticalCenter: parent.verticalCenter
                    width: trackLinkRow.implicitWidth
                    height: trackLinkRow.implicitHeight
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Popups.toggleQuickPage("media", islandWindow.modelData)

                    Row {
                        id: trackLinkRow
                        spacing: 10

                        ClippingRectangle {
                            id: artBox
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22
                            height: 22
                            radius: 5
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.controlOutline

                            Image {
                                anchors.fill: parent
                                visible: MediaService.mprisPlayer !== null && MediaService.mprisPlayer.trackArtUrl !== ""
                                source: MediaService.mprisPlayer !== null ? MediaService.mprisPlayer.trackArtUrl : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                            }

                            // A note glyph when the track has no art.
                            MediaPlayerIcon {
                                anchors.centerIn: parent
                                visible: MediaService.mprisPlayer === null || MediaService.mprisPlayer.trackArtUrl === ""
                                iconSize: 14
                                iconType: "stopped"
                                iconColor: Theme.iconDim
                            }
                        }

                        // The 440 cap less the capsule's 14px sides leaves
                        // 412 for the row. The title gets what the dots, art,
                        // artist, elapsed time, playing icon and the five
                        // 10px gaps leave, at least 60.
                        Text {
                            id: titleText
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(titleText.implicitWidth, 200, Math.max(60,
                                412 - playingDots.width - artBox.width - playingArtist.width
                                    - playingElapsed.width - playingIcon.width - 50))
                            text: MediaService.mprisPlayer !== null ? MediaService.mprisPlayer.trackTitle : ""
                            color: Theme.text
                            font.pixelSize: Theme.fontBody
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }
                }

                Text {
                    id: playingArtist
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 100)
                    text: MediaService.mprisPlayer !== null ? MediaService.mprisPlayer.trackArtist : ""
                    color: Theme.textDim
                    font.pixelSize: Theme.fontLabel
                    elide: Text.ElideRight
                }

                Text {
                    id: playingElapsed
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        var seconds = MediaService.mprisPlayer !== null ? MediaService.mprisPlayer.position : 0;
                        if (!seconds || seconds < 0 || isNaN(seconds)) return "0:00";
                        var m = Math.floor(seconds / 60);
                        var s = Math.floor(seconds % 60);
                        return m + ":" + (s < 10 ? "0" : "") + s;
                    }
                    color: Theme.textDim
                    font.pixelSize: Theme.fontLabel
                    // Tabular digits, so the width can't change every second.
                    font.features: { "tnum": 1 }
                }

                MediaPlayerIcon {
                    id: playingIcon
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: 14
                    iconType: "playing"
                    iconColor: MediaService.mediaAccent
                    animTime: AnimClock.time
                }
            }

            Row {
                id: osdRow
                anchors.centerIn: parent
                spacing: 10
                visible: islandWindow.mode === "osd"

                VolumeIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: islandWindow.osdKind === "volume"
                    volume: AudioService.volumePercent
                    muted: AudioService.volumeMuted
                }

                BrightnessIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: islandWindow.osdKind === "brightness"
                    percent: BrightnessService.brightnessPercent
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 180
                    height: 4
                    radius: 2
                    // Faint white track: anything darker is nearly invisible
                    // on the black capsule.
                    color: Qt.rgba(1, 1, 1, 0.20)

                    Rectangle {
                        width: parent.width * Math.min(1, islandWindow.osdPercent / 100)
                        height: 4
                        radius: 2
                        color: Theme.accent
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    text: islandWindow.osdPercent
                    color: Theme.text
                    font.pixelSize: Theme.fontBody
                }
            }

            Row {
                id: notificationRow
                anchors.centerIn: parent
                spacing: 10
                visible: islandWindow.mode === "notification"

                BellIcon {
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        x: parent.width - 4
                        y: -1
                        width: 6
                        height: 6
                        radius: 3
                        color: Theme.accentDanger
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 250
                    text: islandWindow.toastContent !== null ? (islandWindow.toastContent.summary || "") : ""
                    color: Theme.text
                    font.pixelSize: Theme.fontBody
                    font.bold: true
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }

                // 14 + 10 + 250 + 10 + 108 fills the 420 capsule less its
                // 14px sides.
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 108
                    text: islandWindow.toastContent !== null
                        ? (islandWindow.toastContent.appName || "Notification") + " · now"
                        : ""
                    color: Theme.textDim
                    font.pixelSize: Theme.fontLabel
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                }
            }
        }
    }
}
