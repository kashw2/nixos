pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

// Default sink/source state straight from PipeWire. Changes made anywhere
// (media keys, pavucontrol, wpctl) arrive immediately, with no polling.
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    // A node's volume/mute properties only stay live while something binds it.
    PwObjectTracker { objects: [root.sink, root.source] }

    readonly property int volumePercent: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool volumeMuted: sink && sink.audio ? sink.audio.muted : false
    readonly property int micGainPercent: source && source.audio ? Math.round(source.audio.volume * 100) : 0
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false

    // Device lists for the volume popup's selectors.
    // Each entry: { id: int, name: string, isDefault: bool }
    readonly property var sinks: deviceList(true, sink)
    readonly property var sources: deviceList(false, source)

    function deviceList(wantSink, current) {
        var out = [];
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (!n.audio || n.isStream || n.isSink !== wantSink) continue;
            out.push({
                id: n.id,
                name: n.description || n.nickname || n.name,
                isDefault: n === current
            });
        }
        return out;
    }

    function setVolume(pct) {
        if (sink && sink.audio) sink.audio.volume = pct / 100;
    }

    function toggleVolumeMute() {
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
    }

    function setMicGain(pct) {
        if (source && source.audio) source.audio.volume = pct / 100;
    }

    function toggleMicMute() {
        if (source && source.audio) source.audio.muted = !source.audio.muted;
    }

    function setDefaultDevice(id) {
        var nodes = Pipewire.nodes.values;
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i];
            if (n.id != id) continue;
            if (n.isSink) Pipewire.preferredDefaultAudioSink = n;
            else Pipewire.preferredDefaultAudioSource = n;
            return;
        }
    }

    // Input level meter. Only captures while something enables it (the
    // volume popup), since monitoring opens a capture stream on the mic.
    property bool meterEnabled: false
    property real micLevel: 0

    PwNodePeakMonitor {
        id: micPeak
        node: root.source
        enabled: root.meterEnabled && root.source !== null
        onEnabledChanged: if (!enabled) root.micLevel = 0
    }

    // `peak` updates per audio buffer (~47 Hz) on a cube-root scale and only
    // signals on change. Sample it at 10 Hz and cube it back to a linear
    // level so the meter's scale and decay match the old pw-cat meter.
    Timer {
        interval: 100
        repeat: true
        running: micPeak.enabled
        onTriggered: {
            var v = Math.min(1, Math.pow(micPeak.peak, 3));
            // Fast attack, gentle decay so the meter feels analog.
            root.micLevel = v > root.micLevel ? v : root.micLevel * 0.7 + v * 0.3;
        }
    }
}
