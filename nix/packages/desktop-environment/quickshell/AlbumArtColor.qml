import QtQuick
import Quickshell
import "."

// Picks an accent colour from an image. ColorQuantizer loads, downscales and
// median-cuts the image on a worker thread, so the UI thread only scores the
// small palette it returns. The score is the same saturation-weighted average
// the old per-pixel sampler used; median cut gives every palette entry an
// equal share of the pixels, so each entry counts like one sample.
// ColorQuantizer reads the file directly, so only local file URLs work.
Item {
    id: root

    property url source
    property color fallback: Theme.accent
    property color dominant: root.fallback

    width: 0
    height: 0

    onSourceChanged: {
        if (root.source == "") root.dominant = root.fallback;
        root.feed();
    }

    Component.onCompleted: root.feed()

    // Hands root.source to the quantizer, but never mid-run: changing its
    // source while it works blocks the UI thread until Qt's whole global
    // thread pool is idle. A newer source waits for the current run to land
    // instead, and any sources in between are skipped.
    function feed() {
        if (quantizer.busy || quantizer.source == root.source) return;
        quantizer.source = root.source;
        // An empty source starts no run.
        quantizer.busy = root.source != "";
    }

    function normalise(r, g, b) {
        var c = Qt.rgba(r, g, b, 1);
        if (c.hsvHue < 0) return root.fallback;
        var s = Math.min(Math.max(c.hsvSaturation, 0.45), 0.85);
        var v = Math.min(Math.max(c.hsvValue, 0.72), 0.96);
        return Qt.hsva(c.hsvHue, s, v, 1);
    }

    function pick(colors) {
        var wr = 0, wg = 0, wb = 0, total = 0;

        for (var i = 0; i < colors.length; i++) {
            var r = colors[i].r, g = colors[i].g, b = colors[i].b;
            var mx = Math.max(r, g, b), mn = Math.min(r, g, b);
            var sat = mx === 0 ? 0 : (mx - mn) / mx;
            var w = sat * sat * mx;
            wr += r * w; wg += g * w; wb += b * w; total += w;
        }

        // Same per-sample cut-off as the old 32x32 sampler (1e-4 over 1024 px).
        if (colors.length === 0 || total / colors.length < 0.0001 / 1024) return root.fallback;

        return root.normalise(wr / total, wg / total, wb / total);
    }

    ColorQuantizer {
        id: quantizer

        property bool busy: false

        // 2^8 = 256 buckets. The score squares saturation, so a bucket that
        // mixes vivid and grey pixels under-counts the vivid ones; at 2^6 a
        // dark wallpaper with sparse colour drifted visibly from a per-pixel
        // score, at 2^8 it stays within a just-noticeable difference.
        depth: 8
        // Longest side of the downscaled copy: 128x72 for a 16:9 wallpaper,
        // 36 pixels per bucket. Decoding the full-size file costs far more
        // than this either way, and it all runs off the UI thread.
        rescaleSize: 128

        onColorsChanged: {
            // Can fire twice for one run; only the first counts.
            if (!quantizer.busy) return;
            quantizer.busy = false;
            // Skip a result for a source that has since changed or cleared.
            if (quantizer.source == root.source) root.dominant = root.pick(quantizer.colors);
            // Deferred so the quantizer is done with this run first.
            Qt.callLater(root.feed);
        }
    }
}
