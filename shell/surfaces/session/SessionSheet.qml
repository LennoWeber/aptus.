pragma ComponentBehavior: Bound
// The session sheet (surfaces/session.md §4, Super+X): Lock, Log out, Restart, Shut down (and
// Suspend when power.allowSuspend) as tiles with keycaps, "Up 3 h 12 min · 7 windows open"
// below; 560 × 176 with the scrim behind (M-27). Lock and Suspend act at once; a risk tile starts
// a 3 s countdown ring, the same key or Enter acts now, Esc or any other key cancels.
// Owner: S6. The keys and the countdown are services/js/session.js's (sheet).
import QtQuick
import qs.core
import qs.components
import qs.services
import "../../services/js/session.js" as S

NotchMode {
    id: root

    // The tiles (session.js tiles for power.allowSuspend).
    property var tiles: S.tiles(!!Config.get("power.allowSuspend"))
    // The sheet's state (session.js sheet state): { selected, armed }.
    property var sheet: S.sheetIdle()
    // The countdown's progress 0 → 1 while a risk tile is armed.
    property real countdown: 0
    // "Up 3 h 12 min" (from /proc/uptime, read when the sheet opens).
    property string uptime: ""
    // The windows the end would close (counted when the sheet opens).
    property int windows: Session.openWindows().length

    readonly property var _t: Tokens.surfaces.session
    readonly property real _pad: Tokens.s7
    readonly property int _countdownMs: Motion.catalogueMs("sessionRing.countdown", false)
    readonly property var _armedTile: {
        for (const t of tiles) if (t.action === sheet.armed) return t;
        return null;
    }

    scrim: true
    bulgeWidth: Math.max(_t.sheetWidth, tiles.length * _t.tileWidth + (tiles.length - 1) * Tokens.s5 + 2 * _pad)
    bulgeHeight: _t.sheetHeight
    keys: [
        { keys: tiles.map(t => t.key).join(" "), does: "Choose" },
        { keys: "← →", does: "Move" },
        { keys: "Enter", does: "Choose, or act now while counting down" },
        { keys: "Esc", does: "Cancel the countdown, or close" }
    ]

    // Esc (SurfaceManager's ladder, the only way Esc reaches the sheet): the "Escape" input
    // through _step; true while it cancelled a countdown, false to let the sheet close.
    function back(): bool {
        const wasArmed = sheet.armed !== "";
        _step({ kind: "key", key: "Escape" });
        return wasArmed;
    }
    // One input through session.js sheetStep; runs its act (Esc's "close" is back()'s answer).
    // A throwing step is logged and disarms (a broken countdown never acts).
    function _step(input: var): void {
        let r;
        try {
            r = S.sheetStep(sheet, tiles, input);
        } catch (e) {
            Log.error("surface.session", "sheet step: " + e);
            countdownAnim.stop();
            countdown = 0;
            sheet = { selected: Math.max(0, Math.min(tiles.length - 1, Number(sheet.selected) || 0)), armed: "" };
            return;
        }
        const wasArmed = sheet.armed;
        sheet = r.state;
        if (sheet.armed !== wasArmed) {
            countdownAnim.stop();
            countdown = 0;
            if (sheet.armed !== "") countdownAnim.restart();
        }
        if (r.act !== "" && r.act !== "close") _run(r.act);
    }
    // Run a tile's action: close the sheet, then Session.lock / suspend / the graceful end.
    function _run(action: string): void {
        Log.info("surface.session", "sheet: " + action);
        closeRequested();
        if (action === "lock") Session.lock();
        else if (action === "suspend") Session.suspend();
        else if (action === "logout") Session.logout();
        else if (action === "reboot") Session.reboot();
        else if (action === "poweroff") Session.poweroff();
    }
    // A key's name for session.js (null: a modifier alone, which never reaches the sheet).
    function _keyName(event: var): var {
        switch (event.key) {
        case Qt.Key_Left: return "Left";
        case Qt.Key_Right: return "Right";
        case Qt.Key_Return: case Qt.Key_Enter: return "Return";
        case Qt.Key_Escape: return "Escape";
        case Qt.Key_Shift: case Qt.Key_Control: case Qt.Key_Alt: case Qt.Key_Meta: case Qt.Key_AltGr:
        case Qt.Key_Super_L: case Qt.Key_Super_R: case Qt.Key_CapsLock: return null;
        }
        const t = String(event.text || "").trim();
        return t !== "" ? t : "Key" + event.key;
    }
    function _onKey(event: var): bool {
        const name = _keyName(event);
        if (name === null || name === "Escape") return false;     // Esc goes up to the ladder
        _step({ kind: "key", key: name });
        return true;
    }

    Component.onCompleted: {
        uptimeRun.start();
        keyItem.forceActiveFocus();
    }

    Run {
        id: uptimeRun
        command: ["cat", "/proc/uptime"]
        onFinished: (stdout, stderr, code) => {
            const s = parseFloat(String(stdout).split(" ")[0]);
            if (code === 0 && isFinite(s) && s >= 0) root.uptime = S.uptimeText(s);
        }
    }
    NumberAnimation {
        id: countdownAnim
        target: root
        property: "countdown"
        from: 0
        to: 1
        duration: root._countdownMs
        onFinished: if (root.sheet.armed !== "") root._step({ kind: "elapsed" })
    }

    Item {
        id: keyItem
        focus: true
        Keys.onPressed: event => {
            if (root._onKey(event)) event.accepted = true;
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: Tokens.s5
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: (root.bulgeWidth - 2 * root._pad - root.tiles.length * root._t.tileWidth) / Math.max(1, root.tiles.length - 1)
            Repeater {
                model: root.tiles
                delegate: SessionTile {
                    required property var modelData
                    required property int index
                    tile: modelData
                    selected: root.sheet.selected === index
                    armed: root.sheet.armed === modelData.action
                    progress: armed ? root.countdown : 0
                    seconds: root._countdownMs / 1000
                    onActivated: root._step({ kind: "click", index: index })
                }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            type: "body"
            ink: root._armedTile ? "crit" : "meta"
            text: root._armedTile ? S.countdownLine(root._armedTile) : root.uptime !== "" ? S.sheetLine(root.uptime, root.windows) : ""
        }
    }
}
