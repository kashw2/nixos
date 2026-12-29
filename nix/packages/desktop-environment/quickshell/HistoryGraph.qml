import QtQuick
import "."

Canvas {
    id: root

    property var history: []
    property var secondaryHistory: []
    property color lineColor: Theme.graphRam
    property color secondaryColor: "transparent"
    property real minValue: 0
    property real maxValue: 100
    property int maxPoints: 60
    property bool showGrid: true
    property bool fillArea: true
    property real lineWidth: 1.5

    onHistoryChanged: if (available) requestPaint()
    onSecondaryHistoryChanged: if (available) requestPaint()
    onLineColorChanged: if (available) requestPaint()
    onSecondaryColorChanged: if (available) requestPaint()
    onMinValueChanged: if (available) requestPaint()
    onMaxValueChanged: if (available) requestPaint()
    onWidthChanged: if (available) requestPaint()
    onHeightChanged: if (available) requestPaint()
    onAvailableChanged: if (available) requestPaint()

    function traceSeries(ctx, h, bottom, top, stepX, offset) {
        for (var i = 0; i < h.length; i++) {
            var x = (offset + i) * stepX;
            var y = height - height * Math.min(1, Math.max(0, (h[i] - bottom) / (top - bottom)));
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
    }

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);

        if (root.showGrid) {
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.12);
            ctx.lineWidth = 0.5;
            for (var g = 1; g <= 3; g++) {
                var gy = height - height * g / 4;
                ctx.beginPath();
                ctx.moveTo(0, gy);
                ctx.lineTo(width, gy);
                ctx.stroke();
            }
        }

        var h = root.history;
        if (!h || h.length < 2) return;

        var bottom = root.minValue;
        var top = Math.max(bottom + 1, root.maxValue);
        var stepX = width / (root.maxPoints - 1);
        var offset = root.maxPoints - h.length;

        if (root.fillArea) {
            ctx.fillStyle = Qt.rgba(root.lineColor.r, root.lineColor.g, root.lineColor.b, 0.15);
            ctx.beginPath();
            root.traceSeries(ctx, h, bottom, top, stepX, offset);
            ctx.lineTo((offset + h.length - 1) * stepX, height);
            ctx.lineTo(offset * stepX, height);
            ctx.closePath();
            ctx.fill();
        }

        ctx.strokeStyle = root.lineColor;
        ctx.lineWidth = root.lineWidth;
        ctx.lineJoin = "round";
        ctx.beginPath();
        root.traceSeries(ctx, h, bottom, top, stepX, offset);
        ctx.stroke();

        var s = root.secondaryHistory;
        if (s && s.length >= 2) {
            ctx.strokeStyle = root.secondaryColor;
            ctx.lineWidth = root.lineWidth;
            ctx.beginPath();
            root.traceSeries(ctx, s, bottom, top, stepX, root.maxPoints - s.length);
            ctx.stroke();
        }
    }
}
