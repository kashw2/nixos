import QtQuick
import "."

VectorIcon {
    id: root

    property color iconColor: Theme.iconPrimary
    property bool muted: false

    designSize: 14
    repaintOn: [iconColor, muted]

    function draw(ctx) {
        ctx.strokeStyle = root.iconColor;
        ctx.fillStyle = root.iconColor;
        ctx.lineWidth = 1.3;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        ctx.beginPath();
        ctx.roundedRect(5, 1, 4, 7, 2, 2);
        ctx.fill();

        ctx.beginPath();
        ctx.arc(7, 6.5, 4, 0, Math.PI);
        ctx.stroke();

        ctx.beginPath();
        ctx.moveTo(7, 10.5);
        ctx.lineTo(7, 12.5);
        ctx.stroke();

        if (root.muted) {
            ctx.beginPath();
            ctx.moveTo(2, 2);
            ctx.lineTo(12, 12);
            ctx.stroke();
        }
    }
}
