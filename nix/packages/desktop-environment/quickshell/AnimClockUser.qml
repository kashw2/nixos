import QtQuick
import "."

// Keeps AnimClock ticking while `active`, normally bound to its owner being
// visible and animating. It counts only its own changes, so an owner that is
// destroyed or rebinds `active` can't leave the clock running or stop it
// under another user.
QtObject {
    id: user

    property bool active: false
    property bool holding: false

    function sync() {
        if (user.active === user.holding) return;
        user.holding = user.active;
        AnimClock.users += user.holding ? 1 : -1;
    }

    onActiveChanged: user.sync()
    Component.onCompleted: user.sync()
    Component.onDestruction: if (user.holding) AnimClock.users -= 1
}
