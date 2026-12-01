pragma Singleton

import Quickshell
import Quickshell.Bluetooth
import QtQuick

// Adapter and device state from BlueZ over D-Bus. Devices are live
// BluetoothDevice objects: read .name/.connected/.battery, call .connect().
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property bool available: adapter !== null
    readonly property bool powered: adapter ? adapter.enabled : false
    readonly property bool scanning: adapter ? adapter.discovering : false

    readonly property var devices: adapter ? adapter.devices.values : []
    readonly property var paired: devices.filter(d => d.paired)
    readonly property var connected: paired.filter(d => d.connected)

    // Unpaired devices worth offering. Unnamed devices report no deviceName
    // and fall back to their address as the alias, so skip those.
    readonly property var discovered: devices.filter(d => !d.paired
        && d.deviceName !== ""
        && d.name !== d.address
        && d.name !== d.address.replace(/:/g, "-"))

    // Set by the shell while the Bluetooth popup is open.
    property bool discover: false

    // `enabled` flips as soon as power-on is requested, before BlueZ has the
    // adapter up, and discovery started then fails with NotReady. Key off
    // BlueZ's reported power state instead.
    readonly property bool ready: adapter !== null && adapter.state === BluetoothAdapterState.Enabled

    onDiscoverChanged: syncDiscovery()
    onReadyChanged: syncDiscovery()
    onAdapterChanged: syncDiscovery()
    // Re-check once BlueZ confirms a start/stop, in case `discover` changed
    // while that request was in flight.
    onScanningChanged: syncDiscovery()

    function syncDiscovery() {
        if (!adapter) return;
        var want = discover && ready;
        if (adapter.discovering !== want) adapter.discovering = want;
    }

    function toggle() {
        if (adapter) adapter.enabled = !adapter.enabled;
    }

    function connectDevice(device) { device.connect(); }
    function disconnectDevice(device) { device.disconnect(); }

    // Pair, then connect once pairing succeeds.
    property var pendingPair: null

    function pairDevice(device) {
        pendingPair = device;
        device.pair();
    }

    Connections {
        target: root.pendingPair
        function onPairedChanged() {
            var d = root.pendingPair;
            if (!d || !d.paired) return;
            root.pendingPair = null;
            d.connect();
        }
    }
}
