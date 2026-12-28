// A drawn magnifier glyph for the search field: a ring and a short handle in
// one round-capped stroke. Drawn, not a font glyph.
import QtQuick
import "."

VectorIcon {
    id: root

    property color iconColor: Theme.iconPrimary

    width: 14
    height: 14
    repaintOn: [root.iconColor]

    function draw(ctx) {
        ctx.strokeStyle = root.iconColor;
        ctx.lineWidth = 1.6;
        ctx.lineCap = "round";

        ctx.beginPath();
        ctx.arc(6, 6, 4.5, 0, Math.PI * 2);
        ctx.stroke();

        ctx.beginPath();
        ctx.moveTo(9.5, 9.5);
        ctx.lineTo(12.5, 12.5);
        ctx.stroke();
    }
}
