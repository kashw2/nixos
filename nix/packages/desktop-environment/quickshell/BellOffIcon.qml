import QtQuick
import "."

VectorIcon {
    id: root

    property color iconColor: Theme.iconPrimary

    designSize: 14
    repaintOn: [iconColor]

    function draw(ctx) {
        ctx.strokeStyle = root.iconColor;
        ctx.fillStyle = root.iconColor;
        ctx.lineWidth = 1.3;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        ctx.beginPath();
        ctx.moveTo(2, 10);
        ctx.quadraticCurveTo(2, 5, 4, 3);
        ctx.quadraticCurveTo(5.5, 0.5, 7, 0.5);
        ctx.quadraticCurveTo(8.5, 0.5, 10, 3);
        ctx.quadraticCurveTo(12, 5, 12, 10);
        ctx.lineTo(13, 11.5);
        ctx.lineTo(1, 11.5);
        ctx.closePath();
        ctx.stroke();
        ctx.fill();

        ctx.globalCompositeOperation = "destination-out";
        ctx.lineWidth = 3.2;
        ctx.beginPath();
        ctx.moveTo(2, 2);
        ctx.lineTo(12, 12);
        ctx.stroke();
        ctx.globalCompositeOperation = "source-over";
        ctx.lineWidth = 1.3;

        ctx.beginPath();
        ctx.moveTo(2, 2);
        ctx.lineTo(12, 12);
        ctx.stroke();
    }
}
