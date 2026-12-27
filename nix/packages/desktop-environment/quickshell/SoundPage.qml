import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

// The quick panel's Sound page: output volume and devices, and the
// microphone's gain, level meter and devices.
Column {
    id: page

    required property var screen

    width: parent ? parent.width : 0
    spacing: 8
    focus: true

    Keys.onEscapePressed: Popups.showQuickPage("main")

    PageHeader { title: "Sound" }

    // Header with mute toggle
    RowLayout {
        width: parent.width

        Text {
            text: "Volume"
            color: Theme.text
            font.pixelSize: Theme.fontTitle
            font.bold: true
            Layout.fillWidth: true
        }

        ToggleSwitch {
            active: !AudioService.volumeMuted
            onClicked: AudioService.toggleVolumeMute()
        }
    }

    RowLayout {
        width: parent.width
        spacing: 10

        // Speaker icon (quiet)
        Canvas {
            width: 12
            height: 12
            Layout.alignment: Qt.AlignVCenter
            property color iconFill: Theme.textDim
            onIconFillChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = iconFill;
                ctx.beginPath();
                ctx.moveTo(1, 4);
                ctx.lineTo(3, 4);
                ctx.lineTo(5.5, 1.5);
                ctx.lineTo(5.5, 10.5);
                ctx.lineTo(3, 8);
                ctx.lineTo(1, 8);
                ctx.closePath();
                ctx.fill();
            }
        }

        Slider {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            value: Math.min(AudioService.volumePercent, 100)
            dimmed: AudioService.volumeMuted
            onMoved: v => AudioService.setVolume(v)
        }

        // Speaker icon (loud)
        Canvas {
            width: 14
            height: 14
            Layout.alignment: Qt.AlignVCenter
            property color iconFill: Theme.iconPrimary
            onIconFillChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = iconFill;
                ctx.lineWidth = 1.2;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.moveTo(0, 5);
                ctx.lineTo(2.5, 5);
                ctx.lineTo(5, 2);
                ctx.lineTo(5, 12);
                ctx.lineTo(2.5, 9);
                ctx.lineTo(0, 9);
                ctx.closePath();
                ctx.fill();
                ctx.strokeStyle = iconFill;
                ctx.beginPath();
                ctx.arc(5.5, 7, 3.5, -Math.PI / 4, Math.PI / 4);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(5.5, 7, 6, -Math.PI / 4, Math.PI / 4);
                ctx.stroke();
            }
        }
    }

    // Percentage label
    Text {
        text: AudioService.volumePercent + "%"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        anchors.horizontalCenter: parent.horizontalCenter
    }

    Column {
        width: parent.width
        spacing: 6
        visible: AudioService.sinks.length > 0

        Text {
            text: "Output"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
        }

        Flickable {
            id: outputFlick
            ScrollBar.vertical: ThinScrollBar {}
            width: parent.width
            height: Math.min(contentHeight, 252)
            contentHeight: outputColumn.implicitHeight
            clip: true

            // Row height 28 plus column spacing 4. Brings the active device
            // into view whenever the list is built or its length changes.
            function scrollToSelected() {
                var devices = AudioService.sinks;
                var selected = 0;
                for (var i = 0; i < devices.length; i++) {
                    if (devices[i].isDefault) selected = i;
                }
                contentY = Math.max(0, Math.min(selected * 32, contentHeight - height));
            }

            Component.onCompleted: scrollToSelected()
            onContentHeightChanged: scrollToSelected()

            Column {
                id: outputColumn
                width: parent.width
                spacing: 4

                Repeater {
                    model: AudioService.sinks

                    AudioDeviceItem {
                        required property int index
                        divider: index < AudioService.sinks.length - 1
                        onActivated: id => AudioService.setDefaultDevice(id)
                    }
                }
            }
        }
    }

    SectionSeparator {}

    // Mic header with mute toggle
    RowLayout {
        width: parent.width

        Text {
            text: "Microphone"
            color: Theme.text
            font.pixelSize: Theme.fontTitle
            font.bold: true
            Layout.fillWidth: true
        }

        ToggleSwitch {
            active: !AudioService.micMuted
            onClicked: AudioService.toggleMicMute()
        }
    }

    RowLayout {
        width: parent.width
        spacing: 10

        // Mic icon (quiet)
        Canvas {
            width: 12
            height: 12
            Layout.alignment: Qt.AlignVCenter
            property color iconFill: Theme.textDim
            onIconFillChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = iconFill;
                ctx.beginPath();
                ctx.roundedRect(4, 0, 4, 7, 2, 2);
                ctx.fill();
                ctx.strokeStyle = iconFill;
                ctx.lineWidth = 1.2;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(6, 6, 4, Math.PI, 0);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(6, 10);
                ctx.lineTo(6, 12);
                ctx.stroke();
            }
        }

        Slider {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            value: Math.min(AudioService.micGainPercent, 100)
            dimmed: AudioService.micMuted
            onMoved: v => AudioService.setMicGain(v)
        }

        // Mic icon (loud)
        Canvas {
            width: 14
            height: 14
            Layout.alignment: Qt.AlignVCenter
            property color iconFill: Theme.iconPrimary
            onIconFillChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = iconFill;
                ctx.beginPath();
                ctx.roundedRect(4.5, 0, 5, 7, 2.5, 2.5);
                ctx.fill();
                ctx.strokeStyle = iconFill;
                ctx.lineWidth = 1.3;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(7, 6, 5, Math.PI, 0);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(7, 11);
                ctx.lineTo(7, 13.5);
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(4, 13.5);
                ctx.lineTo(10, 13.5);
                ctx.stroke();
            }
        }
    }

    // Mic percentage label
    Text {
        text: AudioService.micGainPercent + "%"
        color: Theme.textDim
        font.pixelSize: Theme.fontLabel
        anchors.horizontalCenter: parent.horizontalCenter
    }

    // Mic input level meter — shows that the input source is
    // actually capturing audio. Bars stay dark when muted.
    Rectangle {
        width: parent.width
        height: 24
        radius: 10
        color: "transparent"

        Row {
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                model: 20

                Rectangle {
                    required property int index
                    property real threshold: (index + 0.5) / 20
                    property bool active: !AudioService.micMuted && AudioService.micLevel >= threshold

                    width: 7
                    height: index < 10 ? 7 : (index < 16 ? 10 : 13)
                    radius: 1
                    anchors.verticalCenter: parent.verticalCenter
                    color: {
                        if (!active) return Qt.rgba(1, 1, 1, 0.12);
                        if (threshold > 0.8) return Qt.rgba(0.95, 0.3, 0.3, 0.9);
                        if (threshold > 0.55) return Qt.rgba(0.95, 0.85, 0.2, 0.85);
                        return Qt.rgba(0.4, 0.85, 0.4, 0.85);
                    }
                    Behavior on color { ColorAnimation { duration: 80 } }
                }
            }
        }
    }

    // Caption shown when muted, otherwise show "Input"
    Text {
        text: AudioService.micMuted ? "input muted" : "input level"
        color: Theme.textDim
        font.pixelSize: Theme.fontCaption
        anchors.horizontalCenter: parent.horizontalCenter
    }

    Column {
        width: parent.width
        spacing: 6
        visible: AudioService.sources.length > 0

        Text {
            text: "Input"
            color: Theme.textDim
            font.pixelSize: Theme.fontLabel
        }

        Flickable {
            id: inputFlick
            ScrollBar.vertical: ThinScrollBar {}
            width: parent.width
            height: Math.min(contentHeight, 252)
            contentHeight: inputColumn.implicitHeight
            clip: true

            // Row height 28 plus column spacing 4. Brings the active device
            // into view whenever the list is built or its length changes.
            function scrollToSelected() {
                var devices = AudioService.sources;
                var selected = 0;
                for (var i = 0; i < devices.length; i++) {
                    if (devices[i].isDefault) selected = i;
                }
                contentY = Math.max(0, Math.min(selected * 32, contentHeight - height));
            }

            Component.onCompleted: scrollToSelected()
            onContentHeightChanged: scrollToSelected()

            Column {
                id: inputColumn
                width: parent.width
                spacing: 4

                Repeater {
                    model: AudioService.sources

                    AudioDeviceItem {
                        required property int index
                        divider: index < AudioService.sources.length - 1
                        onActivated: id => AudioService.setDefaultDevice(id)
                    }
                }
            }
        }
    }
}
