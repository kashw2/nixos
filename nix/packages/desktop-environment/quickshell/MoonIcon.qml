import QtQuick
import "."

VectorIcon {
    id: root

    property color iconColor: Theme.iconPrimary

    designSize: 14
    repaintOn: [iconColor]

    function draw(ctx) {
        ctx.fillStyle = root.iconColor;
        ctx.lineWidth = 1.3;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        ctx.beginPath();
        ctx.arc(7, 7, 5.5, 0, Math.PI * 2);
        ctx.fill();

        ctx.globalCompositeOperation = "destination-out";
        ctx.beginPath();
        ctx.arc(9.5, 5, 4.5, 0, Math.PI * 2);
        ctx.fill();
        ctx.globalCompositeOperation = "source-over";
    }
}
