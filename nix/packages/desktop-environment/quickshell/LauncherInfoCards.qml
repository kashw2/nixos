import Quickshell
import QtQuick
import "."

Item {
    id: root
    property bool shown: false
    property real travel: 40

    readonly property int spacing: 10
    readonly property int collapsedHeight: 148
    readonly property int expandedHeight: 320
    readonly property bool mediaVisible: MediaService.mprisPlayer !== null
    readonly property int cardCount: 3 + (mediaVisible ? 1 : 0) + (BatteryService.available ? 1 : 0)
    readonly property real cardWidth: (width - (cardCount - 1) * spacing) / cardCount

    // -1 when every card is collapsed, otherwise the open card's slot.
    property int expandedSlot: -1

    implicitHeight: expandedSlot >= 0 ? expandedHeight : collapsedHeight
    Behavior on implicitHeight {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    onShownChanged: if (!shown) expandedSlot = -1;

    function titleCase(s) {
        return s.length > 0 ? s.charAt(0).toUpperCase() + s.slice(1) : "";
    }

    function toggleSlot(slot) {
        expandedSlot = expandedSlot === slot ? -1 : slot;
    }

    // Entry stagger counts visible cards, so a hidden media card doesn't leave
    // a gap in the sequence.
    function staggerFor(slot) {
        return slot - (slot > 2 && !mediaVisible ? 1 : 0);
    }

    component InfoCard: Rectangle {
        id: card
        property int slot: 0
        property bool expandable: false

        readonly property bool expanded: card.expandable && root.expandedSlot === card.slot

        width: root.cardWidth
        height: card.expanded ? root.expandedHeight : root.collapsedHeight
        radius: 18
        color: Theme.panelBg
        border.width: 1
        border.color: Theme.hairline
        clip: true

        Behavior on height {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        opacity: root.shown ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        transform: Translate {
            y: root.shown ? 0 : root.travel
            Behavior on y {
                SequentialAnimation {
                    PauseAnimation { duration: root.staggerFor(card.slot) * 60 }
                    NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: {
                if (card.expandable) root.toggleSlot(card.slot);
                else root.expandedSlot = -1;
            }
        }

        Canvas {
            id: chevron
            visible: card.expandable
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 10
            anchors.topMargin: 10
            width: 12
            height: 12

            property color strokeColor: card.expanded ? Theme.text : Theme.iconDim
            onStrokeColorChanged: if (available) requestPaint()
            onAvailableChanged: if (available) requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.strokeStyle = strokeColor;
                ctx.lineWidth = 1.4;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.moveTo(2.5, 4.5);
                ctx.lineTo(6, 8);
                ctx.lineTo(9.5, 4.5);
                ctx.stroke();
            }

            transform: Rotation {
                origin.x: 6
                origin.y: 6
                angle: card.expanded ? 180 : 0
                Behavior on angle { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }
        }
    }

    component Meter: Item {
        id: meter
        property string label: ""
        property string value: ""
        property real fraction: 0
        property var history: null
        property color barColor: Theme.graphRam

        width: parent ? parent.width : 0
        height: 28

        Text {
            anchors.left: parent.left
            anchors.top: parent.top
            text: meter.label
            color: Theme.textDim
            font.pixelSize: Theme.fontCaption
            font.weight: Font.DemiBold
            font.letterSpacing: 0.6
        }

        Text {
            anchors.right: parent.right
            anchors.top: parent.top
            text: meter.value
            color: Theme.text
            font.pixelSize: Theme.fontCaption
            font.bold: true
        }

        HistoryGraph {
            anchors.bottom: parent.bottom
            visible: meter.history !== null
            width: parent.width
            height: 14
            history: meter.history !== null ? meter.history : []
            level: meter.fraction
            lineColor: Qt.rgba(meter.barColor.r, meter.barColor.g, meter.barColor.b, 0.9)
            showGrid: false
            areaAlpha: 0.18
            lineWidth: 1.2
        }

        Rectangle {
            anchors.bottom: parent.bottom
            visible: meter.history === null
            width: parent.width
            height: 4
            radius: 2
            color: Theme.hairline

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, meter.fraction))
                height: parent.height
                radius: 2
                color: meter.barColor
                Behavior on width { NumberAnimation { duration: 300 } }
            }
        }
    }

    component TransportButton: Rectangle {
        id: btn
        property string glyph: ""
        signal activated()

        width: 26
        height: 26
        radius: 13
        color: "transparent"
        border.width: hover.containsMouse ? 1 : 0
        border.color: Theme.controlOutline

        Text {
            anchors.centerIn: parent
            text: btn.glyph
            color: btn.enabled ? Theme.text : Theme.iconDim
            font.pixelSize: 13
        }

        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            onClicked: btn.activated()
        }
    }

    component DetailRow: Item {
        id: detail
        property string label: ""
        property string value: ""

        width: parent ? parent.width : 0
        height: 17

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: detail.label
            color: Theme.textDim
            font.pixelSize: Theme.fontCaption
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: detail.value
            color: Theme.text
            font.pixelSize: Theme.fontCaption
            font.bold: true
        }
    }

    Row {
        width: parent.width
        spacing: root.spacing

        InfoCard {
            id: weatherCard
            slot: 0
            expandable: true

            readonly property string caption: {
                var parts = [];
                if (WeatherService.condition !== "") parts.push(root.titleCase(WeatherService.condition));
                if (WeatherService.locationName !== "") parts.push(WeatherService.locationName);
                return parts.join(" · ");
            }

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                Row {
                    width: parent.width - 18
                    spacing: 10

                    WeatherIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        iconSize: 34
                        iconType: WeatherService.iconType
                        animTime: AnimClock.time
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 44
                        spacing: 1

                        Text {
                            text: WeatherService.temp !== "" ? WeatherService.temp : "—"
                            color: Theme.text
                            font.pixelSize: 22
                            font.bold: true
                        }

                        Text {
                            width: parent.width
                            text: weatherCard.caption !== "" ? weatherCard.caption : "No weather data"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }
                }

                Row {
                    width: parent.width
                    spacing: 6
                    visible: !weatherCard.expanded

                    Repeater {
                        model: WeatherService.forecast.slice(1, 4)

                        Rectangle {
                            id: forecastCell
                            required property var modelData
                            required property int index

                            width: (parent.width - 12) / 3
                            height: 58
                            radius: 8
                            color: "transparent"

                            Rectangle {
                                id: forecastDivider
                                visible: forecastCell.index < 2
                                anchors.left: parent.right
                                anchors.leftMargin: 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: 40
                                color: Theme.hairline
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 1

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: WeatherService.dayNameFor(forecastCell.modelData.date)
                                    color: Theme.textDim
                                    font.pixelSize: Theme.fontCaption
                                    font.bold: true
                                }

                                WeatherIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    iconSize: 22
                                    iconType: WeatherService.weatherCodeToIconType(forecastCell.modelData.weatherCode)
                                    animTime: AnimClock.time + forecastCell.index * 0.37
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: forecastCell.modelData.tempMax + "° / " + forecastCell.modelData.tempMin + "°"
                                    color: Theme.text
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2
                    visible: weatherCard.expanded

                    Repeater {
                        model: weatherCard.expanded ? WeatherService.forecast : []

                        Item {
                            id: dayRow
                            required property var modelData
                            required property int index

                            width: parent.width
                            height: 24

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                text: dayRow.index === 0 ? "Today" : WeatherService.dayNameFor(dayRow.modelData.date)
                                color: dayRow.index === 0 ? Theme.text : Theme.textDim
                                font.pixelSize: Theme.fontCaption
                                font.bold: dayRow.index === 0
                                elide: Text.ElideRight
                            }

                            WeatherIcon {
                                anchors.left: parent.left
                                anchors.leftMargin: 34
                                anchors.verticalCenter: parent.verticalCenter
                                iconSize: 18
                                iconType: WeatherService.weatherCodeToIconType(dayRow.modelData.weatherCode)
                                animTime: AnimClock.time + dayRow.index * 0.37
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 58
                                anchors.verticalCenter: parent.verticalCenter
                                text: dayRow.modelData.tempMax + "° / " + dayRow.modelData.tempMin + "°"
                                color: Theme.text
                                font.pixelSize: Theme.fontCaption
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: {
                                    var m = dayRow.modelData;
                                    var bits = [];
                                    if (m.precipChance > 0) bits.push(m.precipChance + "%");
                                    if (m.humidity !== null && m.humidity !== undefined) bits.push(m.humidity + "rh");
                                    if (m.windSpeed !== null && m.windSpeed !== undefined)
                                        bits.push(m.windSpeed + " " + WeatherService.compassFor(m.windDir));
                                    return bits.join("  ");
                                }
                                color: Theme.textDim
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        InfoCard {
            id: clockCard
            slot: 1

            SystemClock {
                id: cardClock
                precision: SystemClock.Minutes
            }

            Column {
                anchors.centerIn: parent
                width: parent.width - 28
                spacing: 3

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 5

                    Text {
                        text: Qt.formatDateTime(cardClock.date, "h:mm")
                        color: Theme.text
                        font.pixelSize: 34
                        font.bold: true
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        text: Qt.formatDateTime(cardClock.date, "AP")
                        color: Theme.textDim
                        font.pixelSize: Theme.fontBody
                        font.bold: true
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(cardClock.date, "dddd")
                    color: Theme.text
                    font.pixelSize: Theme.fontBody
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(cardClock.date, "d MMMM yyyy")
                    color: Theme.textDim
                    font.pixelSize: Theme.fontCaption
                }
            }
        }

        InfoCard {
            id: mediaCard
            slot: 2
            visible: root.mediaVisible

            readonly property var player: MediaService.mprisPlayer
            readonly property bool hasPlayer: player !== null
            readonly property bool isPlaying: hasPlayer && player.isPlaying

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                Row {
                    width: parent.width
                    spacing: 12

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 52
                        height: 52
                        radius: 8
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.controlOutline
                        clip: true

                        Image {
                            anchors.fill: parent
                            visible: mediaCard.hasPlayer && mediaCard.player.trackArtUrl !== ""
                            source: mediaCard.hasPlayer ? mediaCard.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                        }

                        MediaPlayerIcon {
                            anchors.centerIn: parent
                            visible: !mediaCard.hasPlayer || mediaCard.player.trackArtUrl === ""
                            iconSize: 26
                            iconType: mediaCard.isPlaying ? "playing" : "paused"
                            iconColor: Theme.iconDim
                            animTime: AnimClock.time
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 64
                        spacing: 2

                        Text {
                            width: parent.width
                            text: mediaCard.isPlaying ? "NOW PLAYING" : "PAUSED"
                            color: Theme.textDim
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1
                        }

                        Text {
                            width: parent.width
                            text: mediaCard.hasPlayer && mediaCard.player.trackTitle !== ""
                                ? mediaCard.player.trackTitle
                                : "Unknown title"
                            color: Theme.text
                            font.pixelSize: Theme.fontTitle
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            visible: mediaCard.hasPlayer && mediaCard.player.trackArtist !== ""
                            text: mediaCard.hasPlayer ? mediaCard.player.trackArtist : ""
                            color: Theme.textDim
                            font.pixelSize: Theme.fontLabel
                            elide: Text.ElideRight
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 10

                    TransportButton {
                        glyph: "⏮"
                        enabled: mediaCard.hasPlayer && mediaCard.player.canGoPrevious
                        onActivated: mediaCard.player.previous()
                    }

                    TransportButton {
                        glyph: mediaCard.isPlaying ? "⏸" : "⏵"
                        enabled: mediaCard.hasPlayer && mediaCard.player.canTogglePlaying
                        onActivated: mediaCard.player.togglePlaying()
                    }

                    TransportButton {
                        glyph: "⏭"
                        enabled: mediaCard.hasPlayer && mediaCard.player.canGoNext
                        onActivated: mediaCard.player.next()
                    }
                }
            }

        }

        InfoCard {
            id: systemCard
            slot: 3
            expandable: true

            readonly property color diskColor: Qt.rgba(0.6, 0.5, 0.8, 0.7)
            readonly property real netTop: Math.max(1, SystemStatsService.netRxPeak)

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 6

                Meter {
                    label: "CPU"
                    value: SystemStatsService.cpuPercent.toFixed(0) + "%"
                        + (SystemStatsService.cpuTemp > 0 ? "  " + SystemStatsService.cpuTemp + "°C" : "")
                    fraction: SystemStatsService.cpuPercent / 100
                    history: SystemStatsService.cpuHistoryCount >= 2 ? SystemStatsService.cpuHistory : null
                    barColor: Theme.graphCpu
                }

                Meter {
                    label: "RAM"
                    value: SystemStatsService.ramUsedGb.toFixed(1) + " / " + SystemStatsService.ramTotalGb.toFixed(1) + " GB"
                    fraction: SystemStatsService.ramPercent / 100
                    history: SystemStatsService.ramHistoryCount >= 2 ? SystemStatsService.ramHistory : null
                    barColor: Theme.graphRam
                }

                Meter {
                    label: "DISK"
                    value: SystemStatsService.diskUsed + " / " + SystemStatsService.diskTotal
                    fraction: SystemStatsService.diskPercent / 100
                    barColor: systemCard.diskColor
                }

                Item {
                    width: parent.width
                    height: 14

                    Text {
                        anchors.left: parent.left
                        text: "↓ " + SystemStatsService.formatBytesPerSec(SystemStatsService.netRxRate)
                        color: Qt.rgba(0.4, 0.8, 0.4, 1.0)
                        font.pixelSize: Theme.fontCaption
                        font.bold: true
                    }

                    Text {
                        anchors.right: parent.right
                        text: "↑ " + SystemStatsService.formatBytesPerSec(SystemStatsService.netTxRate)
                        color: Qt.rgba(0.95, 0.6, 0.3, 1.0)
                        font.pixelSize: Theme.fontCaption
                        font.bold: true
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6
                    visible: systemCard.expanded

                    Text {
                        text: "NETWORK"
                        color: Theme.textDim
                        font.pixelSize: Theme.fontCaption
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.6
                    }

                    HistoryGraph {
                        width: parent.width
                        height: 40
                        history: systemCard.expanded ? SystemStatsService.netRxHistory : []
                        maxValue: systemCard.netTop
                        lineColor: Qt.rgba(0.4, 0.8, 0.4, 0.9)
                    }

                    HistoryGraph {
                        width: parent.width
                        height: 40
                        history: systemCard.expanded ? SystemStatsService.netTxHistory : []
                        maxValue: systemCard.netTop
                        lineColor: Qt.rgba(0.95, 0.6, 0.3, 0.9)
                    }

                    DetailRow {
                        label: "Peak down"
                        value: SystemStatsService.formatBytesPerSec(SystemStatsService.netRxPeak)
                    }
                }
            }
        }

        InfoCard {
            id: batteryCard
            slot: 4
            visible: BatteryService.available

            readonly property color levelColor: BatteryService.charging ? Theme.toggleGreen
                : BatteryService.percent <= 10 ? Theme.accentDanger
                : BatteryService.percent <= 20 ? Qt.rgba(0.95, 0.5, 0.15, 0.85)
                : Theme.graphRam

            Column {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                Row {
                    width: parent.width
                    spacing: 10

                    BatteryIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        percent: BatteryService.percent
                        charging: BatteryService.charging
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 34
                        spacing: 1

                        Text {
                            text: BatteryService.percent + "%"
                            color: Theme.text
                            font.pixelSize: 22
                            font.bold: true
                        }

                        Text {
                            width: parent.width
                            text: BatteryService.charging ? "Charging" : root.titleCase(BatteryService.status)
                            color: Theme.textDim
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Theme.hairline

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, BatteryService.percent / 100))
                        height: parent.height
                        radius: 2
                        color: batteryCard.levelColor
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 2

                    DetailRow {
                        label: BatteryService.charging ? "Time to full" : "Time left"
                        value: BatteryService.timeRemaining !== "" ? BatteryService.timeRemaining : "—"
                    }

                    DetailRow {
                        label: "Power draw"
                        value: BatteryService.powerDraw !== "" ? BatteryService.powerDraw : "—"
                    }

                    DetailRow {
                        label: "Health"
                        value: BatteryService.healthPercent + "%"
                    }
                }
            }
        }
    }
}
