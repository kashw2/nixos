import Quickshell
import Quickshell.Networking
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "."

// The quick-settings panel the capsule opens: the clock, date, weather,
// battery and power button; five toggle tiles; the volume and brightness
// sliders; CPU and memory; and the notification history.
Variants {
    id: root

    required property var shell

    model: Popups.popupScreens("quick")

    BasePopup {
        id: popup
        popupName: "quick"
        popupWidth: 440
        padding: 16
        spacing: 12
        cardRadius: 18
        backgroundColor: Theme.panelBg
        maxImplicitHeight: popup.modelData.height - 60

        SystemClock {
            id: clock
            precision: SystemClock.Minutes
        }

        // === Header: clock, date and weather, battery, power ===
        RowLayout {
            width: parent.width
            spacing: 12

            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Text {
                    id: clockText
                    // "h" alone is 24-hour in Qt, so format with AP and
                    // drop it.
                    text: Qt.formatDateTime(clock.date, "h:mm AP").split(" ")[0]
                    color: Theme.text
                    font.pixelSize: 30
                    font.bold: true
                }

                Text {
                    anchors.baseline: clockText.baseline
                    text: Qt.formatDateTime(clock.date, "AP")
                    color: Theme.textDim
                    font.pixelSize: Theme.fontLabel
                }
            }

            // Takes the width the clock, battery and power button leave, so
            // a long date or weather line elides instead of pushing them
            // off the card.
            Column {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                spacing: 2

                Text {
                    width: parent.width
                    text: Qt.formatDateTime(clock.date, "dddd d MMMM")
                    color: Theme.text
                    font.pixelSize: Theme.fontTitle
                    font.bold: true
                    elide: Text.ElideRight
                }

                Item {
                    visible: WeatherService.condition !== ""
                    width: Math.min(weatherIcon.width + 4 + weatherText.implicitWidth
                        + (weatherEffectText.visible ? 4 + weatherEffectText.implicitWidth : 0), parent.width)
                    height: 16

                    WeatherIcon {
                        id: weatherIcon
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 14
                        iconType: WeatherService.iconType
                        animTime: AnimClock.time
                    }

                    Text {
                        id: weatherText
                        anchors.left: weatherIcon.right
                        anchors.leftMargin: 4
                        anchors.right: weatherEffectText.visible ? weatherEffectText.left : parent.right
                        anchors.rightMargin: weatherEffectText.visible ? 4 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: WeatherService.temp + " · " + WeatherService.condition
                        color: Theme.textDim
                        font.pixelSize: Theme.fontLabel
                        elide: Text.ElideRight
                    }

                    // The effect picked by right-clicking ("(off)",
                    // "(rain)" ...), kept clear of the condition's elision.
                    Text {
                        id: weatherEffectText
                        visible: WeatherService.effectOverride !== ""
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "(" + (WeatherService.effectOverride === "none" ? "off" : WeatherService.effectOverride) + ")"
                        color: Theme.textDim
                        font.pixelSize: Theme.fontLabel
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                WeatherService.cycleEffect();
                            } else {
                                Popups.togglePopup("weather", popup.modelData);
                            }
                        }
                    }
                }
            }

            Item {
                visible: BatteryService.available
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: batteryRow.implicitWidth
                implicitHeight: batteryRow.implicitHeight

                Row {
                    id: batteryRow
                    spacing: 6

                    BatteryIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        percent: BatteryService.percent
                        charging: BatteryService.charging
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: BatteryService.percent + "%"
                        color: Theme.text
                        font.pixelSize: Theme.fontBody
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Popups.togglePopup("battery", popup.modelData)
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 16
                color: Theme.panelTile

                PowerIcon {
                    anchors.centerIn: parent
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Popups.togglePopup("power", popup.modelData)
                }
            }
        }

        // === Tiles ===
        GridLayout {
            width: parent.width
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            QuickTile {
                id: wifiTile
                title: "Wi-Fi"
                active: Networking.wifiEnabled
                status: NetworkService.ethernetConnected ? "Ethernet"
                      : NetworkService.connectedNetwork ? NetworkService.connectedNetwork.name
                      : (Networking.wifiEnabled ? "On" : "Off")
                hasDetails: true
                onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                onDetailsClicked: {
                    Popups.togglePopup("wifi", popup.modelData);
                    if (Popups.activePopup === "wifi" && NetworkService.wifiDev) NetworkService.wifiDev.scannerEnabled = true;
                    NetworkService.selectedNetworkName = "";
                    NetworkService.passwordInput = "";
                }

                WifiIcon {
                    anchors.centerIn: parent
                    visible: !NetworkService.ethernetConnected
                    wifiEnabled: Networking.wifiEnabled
                    iconColor: wifiTile.active ? Theme.textOnAccent : Theme.iconPrimary
                }

                EthernetIcon {
                    anchors.centerIn: parent
                    visible: NetworkService.ethernetConnected
                    active: Networking.wifiEnabled
                    iconColor: wifiTile.active ? Theme.textOnAccent : Theme.iconPrimary
                }
            }

            QuickTile {
                id: bluetoothTile
                title: "Bluetooth"
                enabled: BluetoothService.available
                active: BluetoothService.powered
                status: !BluetoothService.available ? "Unavailable"
                      : BluetoothService.connected.length > 0 ? BluetoothService.connected[0].name
                      : (BluetoothService.powered ? "On" : "Off")
                hasDetails: true
                onClicked: {
                    if (BluetoothService.available) BluetoothService.toggle();
                }
                onDetailsClicked: Popups.togglePopup("bt", popup.modelData)

                BluetoothIcon {
                    anchors.centerIn: parent
                    powered: BluetoothService.powered
                    iconColor: bluetoothTile.active ? Theme.textOnAccent : Theme.iconPrimary
                }
            }

            QuickTile {
                id: doNotDisturbTile
                title: "Do not disturb"
                active: NotificationService.doNotDisturb
                status: NotificationService.doNotDisturb ? "On" : "Off"
                onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb

                BellOffIcon {
                    anchors.centerIn: parent
                    iconSize: 18
                    iconColor: doNotDisturbTile.active ? Theme.textOnAccent : Theme.iconPrimary
                }
            }

            QuickTile {
                id: nightLightTile
                title: "Night light"
                active: root.shell.nightLight
                status: root.shell.nightLight ? "On" : "Off"
                onClicked: root.shell.nightLight = !root.shell.nightLight

                MoonIcon {
                    anchors.centerIn: parent
                    iconSize: 18
                    iconColor: nightLightTile.active ? Theme.textOnAccent : Theme.iconPrimary
                }
            }

            QuickTile {
                id: microphoneTile
                Layout.columnSpan: 2
                Layout.fillWidth: true
                title: "Microphone"
                // Without an input device the tile is inactive and its body
                // does nothing; the detail area still opens the volume popup.
                active: AudioService.source !== null && !AudioService.micMuted
                status: AudioService.source === null ? "Unavailable"
                      : (AudioService.micMuted ? "Off" : "On")
                hasDetails: true
                onClicked: {
                    if (AudioService.source !== null) AudioService.toggleMicMute();
                }
                onDetailsClicked: Popups.togglePopup("volume", popup.modelData)

                MicIcon {
                    anchors.centerIn: parent
                    iconSize: 18
                    muted: AudioService.micMuted
                    iconColor: microphoneTile.active ? Theme.textOnAccent : Theme.iconPrimary
                }
            }
        }

        // === Volume ===
        RowLayout {
            width: parent.width
            spacing: 12

            Item {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20

                VolumeIcon {
                    anchors.centerIn: parent
                    volume: AudioService.volumePercent
                    muted: AudioService.volumeMuted
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AudioService.toggleVolumeMute()
                }
            }

            Slider {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                color: Theme.panelTile
                value: AudioService.volumePercent
                dimmed: AudioService.volumeMuted
                onMoved: v => AudioService.setVolume(v)
            }

            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
                text: AudioService.volumePercent + "%"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
        }

        // === Brightness ===
        RowLayout {
            visible: BrightnessService.hasBrightness
            width: parent.width
            spacing: 12

            Item {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20

                BrightnessIcon {
                    anchors.centerIn: parent
                    percent: BrightnessService.brightnessPercent
                }
            }

            Slider {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                color: Theme.panelTile
                value: BrightnessService.brightnessPercent
                onMoved: v => BrightnessService.setBrightness(Math.max(1, v))
            }

            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
                text: BrightnessService.brightnessPercent + "%"
                color: Theme.text
                font.pixelSize: Theme.fontBody
            }
        }

        SectionSeparator {
            color: Theme.hairline
        }

        // === CPU and memory ===
        Item {
            width: parent.width
            implicitHeight: statsRow.implicitHeight

            RowLayout {
                id: statsRow
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 16

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 8

                    Column {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            text: "CPU"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontLabel
                        }

                        Text {
                            text: Math.round(SystemStatsService.cpuPercent) + "%"
                            color: Theme.text
                            font.pixelSize: Theme.fontTitle
                        }
                    }

                    HistoryGraph {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 120
                        Layout.preferredHeight: 24
                        history: SystemStatsService.cpuHistory
                        lineColor: Theme.graphCpu
                        showGrid: false
                        fillArea: false
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 8

                    Column {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        Text {
                            text: "Memory"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontLabel
                        }

                        Text {
                            text: Math.round(SystemStatsService.ramPercent) + "%"
                            color: Theme.text
                            font.pixelSize: Theme.fontTitle
                        }
                    }

                    HistoryGraph {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 120
                        Layout.preferredHeight: 24
                        history: SystemStatsService.ramHistory
                        lineColor: Theme.graphRam
                        showGrid: false
                        fillArea: false
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Popups.togglePopup("sysMon", popup.modelData)
            }
        }

        SectionSeparator {
            color: Theme.hairline
        }

        // === Notifications ===
        RowLayout {
            width: parent.width
            spacing: 6

            Text {
                text: "Notifications"
                color: Theme.text
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }

            // Count badge
            Rectangle {
                visible: NotificationService.notifCount > 0
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Math.max(16, countText.implicitWidth + 8)
                Layout.preferredHeight: 16
                radius: 8
                color: Theme.accentDanger

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: NotificationService.notifCount > 99 ? "99+" : NotificationService.notifCount
                    color: "#ffffff"
                    font.pixelSize: Theme.fontCaption
                    font.bold: true
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // Clear all button
            Rectangle {
                visible: NotificationService.notifCount > 0
                Layout.preferredWidth: clearText.implicitWidth + 12
                Layout.preferredHeight: 20
                radius: 4
                color: clearHover.containsMouse ? Theme.panelTile : "transparent"

                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Text {
                    id: clearText
                    anchors.centerIn: parent
                    text: "Clear all"
                    color: Theme.textDim
                    font.pixelSize: Theme.fontLabel
                }

                MouseArea {
                    id: clearHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotificationService.clearNotifications()
                }
            }
        }

        // Empty state
        Text {
            visible: NotificationService.notifCount === 0
            text: "No notifications"
            color: Theme.iconDim
            font.pixelSize: Theme.fontBody
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            topPadding: 20
            bottomPadding: 20
        }

        // Notification list. Three plain items (about 213px) fit under the
        // cap; it scrolls past them.
        Flickable {
            // ThinScrollBar draws its handle even when everything fits, so
            // hide it until the list overflows.
            ScrollBar.vertical: ThinScrollBar {
                id: notificationScrollBar
                visible: notificationScrollBar.size < 1.0
            }
            visible: NotificationService.notifCount > 0
            width: parent.width
            height: Math.min(contentHeight, 230)
            contentHeight: notifList.implicitHeight
            clip: true

            Column {
                id: notifList
                width: parent.width
                spacing: 6

                Repeater {
                    model: NotificationService.notifHistory

                    // The shade's translucent-black fills vanish on this
                    // near-black card, so use light ones.
                    NotificationItem {
                        width: notifList.width
                        cardColor: Theme.panelTile
                        cardHoverColor: Qt.rgba(1, 1, 1, 0.14)
                        buttonColor: Theme.panelTile
                        buttonHoverColor: Qt.rgba(1, 1, 1, 0.14)
                        onDismissed: NotificationService.dismissNotification(index)
                    }
                }
            }
        }
    }
}
