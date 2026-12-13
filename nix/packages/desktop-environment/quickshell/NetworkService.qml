pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Networking
import QtQuick
import "."

// Wi-Fi and wired state from NetworkManager, the Wi-Fi popup's form state,
// and connecting to WPA-EAP networks through nmcli.
Singleton {
    id: root

    property string selectedNetworkName: ""
    property string passwordInput: ""
    property string eapIdentityInput: ""
    property string eapPasswordInput: ""
    property bool eapConnecting: false
    property string eapError: ""

    property var wifiDev: {
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi) return devs[i];
        }
        return null;
    }

    property var connectedNetwork: {
        if (!wifiDev) return null;
        var nets = wifiDev.networks.values;
        for (var i = 0; i < nets.length; i++) {
            if (nets[i].connected) return nets[i];
        }
        return null;
    }

    readonly property var wiredDev: {
        var devs = Networking.devices.values;
        for (var i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wired && devs[i].connected) return devs[i];
        }
        return null;
    }
    readonly property bool ethernetConnected: wiredDev !== null
    readonly property string ethernetInterface: wiredDev ? wiredDev.name : ""

    function startEapConnection(ssid, identity, password) {
        // Random v4 UUID for the new profile; it only has to be unique.
        eapConnectionAdd.uuid = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
            var r = Math.floor(Math.random() * 16);
            return (c === "x" ? r : (r & 3) | 8).toString(16);
        });
        eapConnectionAdd.ssid = ssid;
        eapConnectionAdd.identity = identity;
        eapPasswordSet.password = password;
        eapConnectionAdd.running = true;
    }

    // The profile is created without its password, which is then set over
    // nmcli's stdin: other users can read a process's arguments from
    // /proc/<pid>/cmdline, but not its stdin. Every step names the profile by
    // UUID, so one that shares its name is never touched.
    Process {
        id: eapConnectionAdd
        property string uuid: ""
        property string ssid: ""
        property string identity: ""
        command: ["nmcli", "connection", "add", "type", "wifi", "connection.uuid", uuid, "con-name", ssid, "ssid", ssid, "wifi-sec.key-mgmt", "wpa-eap", "802-1x.eap", "peap", "802-1x.phase2-auth", "mschapv2", "802-1x.identity", identity]
        onExited: (code, status) => {
            if (code === 0) {
                eapPasswordSet.uuid = uuid;
                eapPasswordSet.stdinEnabled = true;
                eapPasswordSet.running = true;
            } else {
                eapPasswordSet.password = "";
                root.eapError = "Failed to create connection profile";
                root.eapConnecting = false;
            }
        }
    }

    Process {
        id: eapPasswordSet
        property string uuid: ""
        property string password: ""
        command: ["nmcli", "connection", "edit", "uuid", uuid]
        // `set` without a value makes nmcli prompt for it and take the next
        // line verbatim; an inline value would lose surrounding spaces.
        // stdin is then closed, so if nmcli wants more input it fails
        // instead of waiting.
        onStarted: {
            write("set 802-1x.password\n" + password + "\nsave\nquit\n");
            password = "";
            stdinEnabled = false;
        }
        onExited: (code, status) => {
            if (code === 0) {
                eapConnectionUp.uuid = uuid;
                eapConnectionUp.running = true;
            } else {
                root.eapError = "Failed to create connection profile";
                root.eapConnecting = false;
                eapConnectionDelete.uuid = uuid;
                eapConnectionDelete.running = true;
            }
        }
    }

    Process {
        id: eapConnectionUp
        property string uuid: ""
        command: ["nmcli", "connection", "up", "uuid", uuid]
        onExited: (code, status) => {
            if (code === 0) {
                root.selectedNetworkName = "";
                root.eapIdentityInput = "";
                root.eapPasswordInput = "";
                root.eapError = "";
                root.eapConnecting = false;
                Popups.closePopup();
            } else {
                root.eapError = "Authentication failed";
                root.eapConnecting = false;
                eapConnectionDelete.uuid = uuid;
                eapConnectionDelete.running = true;
            }
        }
    }

    Process {
        id: eapConnectionDelete
        property string uuid: ""
        command: ["nmcli", "connection", "delete", "uuid", uuid]
    }
}
