pragma ComponentBehavior: Bound
// The Deck's Bluetooth page (surfaces/deck.md §8 Bluetooth): the adapter switch; connected
// devices first (battery % if reported), then paired, then "Nearby" while discovering (only while
// this page shows, at most deck.bluetoothDiscoveryMaxMs). A click connects or disconnects; right
// click or the chevron: Disconnect, Forget (risk), Rename, trust. A nearby device pairs: "Pairing…",
// a passkey to confirm (six digits, Confirm / Cancel) or a PIN field.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P
import "../bar/js/bar.js" as BarJs

DeckPage {
    id: root

    title: "Bluetooth"
    hasSwitch: true
    switchName: "Bluetooth"
    switchOn: Bt.enabled
    switchReason: !Bt.available ? "No Bluetooth adapter" : Bt.blocked ? "Blocked by hardware switch" : ""
    note: Bt.discovering ? "Searching" : ""
    rows: P.pageRows(true, sections, [])
    summary: ({ rows: sections.map(s => ({ id: s.id, rows: s.rows.map(r => r.id) })), discovering: Bt.discovering,
                renaming: renaming,
                pairing: Bt.pairing ? { address: Bt.pairing.address, phase: Bt.pairing.phase, passkey: Bt.pairing.passkey,
                                        error: Bt.pairing.error } : null })

    // The list (pages.js Bluetooth sections).
    readonly property var sections: Bt.enabled ? P.btSections(Bt.devices, Bt.discovering, Bt.pairing) : []
    // The device being renamed ("" none).
    property string renaming: ""
    readonly property ListModel rowModel: ListModel {}

    function pageKey(event: var): bool {
        if (event.key === Qt.Key_Escape) {
            if (renaming !== "") { renaming = ""; return true; }
            if (Bt.pairing && Bt.pairing.phase !== "done") { _cancel(); return true; }
            return false;
        }
        const row = _row(focusId);
        if (!row) return false;
        if (isEnter(event) && isShift(event)) {
            const it = rowItem(focusId);
            if (it) _menu(row.address, it.mapToItem(root, it.width / 2, it.height).x, it.mapToItem(root, 0, it.height).y);
            return true;
        }
        const view = P.pairingView(Bt.pairing, row.address);
        if (isEnter(event) && view && (view.phase === "confirm" || view.phase === "authorize")) { Bt.confirmPairing(true); return true; }
        if (isEnter(event) && view && view.phase !== "failed") return true;     // pairing: wait
        if (isEnter(event)) { _rowClicked(row.address); return true; }
        return false;
    }
    // A click: connect / disconnect, or pair a nearby device (again after a failure).
    function _rowClicked(address: string): void {
        const d = Bt.devices.find(x => x.address === address);
        if (!d) return;
        if (Bt.pairing && Bt.pairing.address === address && Bt.pairing.phase === "failed") {
            Bt.clearPairing();
            Bt.pair(address);
        } else if (d.connected) {
            Bt.disconnectDevice(address);
        } else if (d.paired) {
            Bt.connectDevice(address);
        } else {
            Bt.pair(address);
        }
    }
    function _menu(address: string, x: real, y: real): void {
        const d = Bt.devices.find(e => e.address === address);
        if (d) openMenu(P.btMenu(d), x, y, row => root._menuAction(address, row));
    }
    function _menuAction(address: string, row: var): void {
        const id = String(row && row.id || "");
        if (id === "bt:disconnect") Bt.disconnectDevice(address);
        else if (id === "bt:connect") Bt.connectDevice(address);
        else if (id === "bt:forget") Bt.forget(address);
        else if (id === "bt:rename") renaming = address;
        else if (id === "bt:trust") Bt.setTrusted(address, true);
        else if (id === "bt:untrust") Bt.setTrusted(address, false);
    }
    function _cancel(): void {
        if (Bt.pairing && Bt.pairing.phase === "failed") Bt.clearPairing();
        else Bt.cancelPairing();
    }
    function _row(id: string): var {
        for (const s of sections) {
            const r = s.rows.find(x => x.id === id);
            if (r) return r;
        }
        return null;
    }
    function _ids(): var {
        const ids = [];
        for (const s of sections) {
            if (s.title !== "") ids.push("title:" + s.id);
            for (const r of s.rows) ids.push(r.id);
        }
        return ids;
    }
    function _discover(): void { Bt.setDiscovering(monitorName, active && Bt.enabled); }

    onSectionsChanged: BarJs.syncIds(rowModel, _ids(), "rid")
    onActiveChanged: _discover()
    onSwitchToggled: on => Bt.setEnabled(on)
    Component.onCompleted: BarJs.syncIds(rowModel, _ids(), "rid")
    Component.onDestruction: Bt.setDiscovering(monitorName, false)
    Connections {
        target: Bt
        // a turn later: the change arrives inside the double's (or BlueZ's) property update, and a
        // write from there would re-enter it
        function onEnabledChanged(): void { Qt.callLater(root._discover); }
    }

    Label {
        x: Tokens.padRowH
        width: parent ? parent.width - 2 * Tokens.padRowH : 0
        visible: root.sections.length === 0
        wrapMode: Text.WordWrap
        ink: "meta"
        text: root.switchReason !== "" ? root.switchReason : !Bt.enabled ? "Bluetooth is off" : "No devices yet"
    }
    Repeater {
        model: root.rowModel
        delegate: Item {
            id: entry
            required property string rid
            readonly property bool isTitle: rid.indexOf("title:") === 0
            readonly property var record: isTitle ? null : root._row(rid)
            // The last record (a row that leaves keeps its text while the list changes); a blank one
            // on a title row.
            property var held: ({ id: "", address: "", name: "", glyph: "", subtitle: "", connected: false, paired: false, busy: false })
            onRecordChanged: if (record) held = record
            objectName: "row:" + rid
            width: parent ? parent.width : 0
            height: isTitle ? titleLabel.height : device.implicitHeight
            Label {
                id: titleLabel
                visible: entry.isTitle
                x: Tokens.padRowH
                height: visible ? implicitHeight + Tokens.s5 : 0
                verticalAlignment: Text.AlignBottom
                bottomPadding: Tokens.s2
                type: "micro"
                ink: "meta"
                text: entry.isTitle ? (root.sections.find(s => "title:" + s.id === entry.rid) || { title: "" }).title : ""
            }
            DeviceRow {
                id: device
                visible: !entry.isTitle
                width: parent.width
                record: entry.record || entry.held
                pairing: entry.record ? P.pairingView(Bt.pairing, entry.record.address) : null
                renaming: entry.record !== null && root.renaming === entry.record.address
                keyboardFocus: root.keyboardNav && root.focusId === entry.rid
                onActivated: root._rowClicked(device.record.address)
                onMenuRequested: (x, y) => { const p = device.mapToItem(root, x, y); root._menu(device.record.address, p.x, p.y); }
                onConfirmed: yes => {
                    if (yes) Bt.confirmPairing(true);
                    else root._cancel();
                }
                onPinEntered: pin => Bt.enterPin(pin)
                onRenamed: name => { Bt.rename(device.record.address, name); root.renaming = ""; }
                onRenameCancelled: root.renaming = ""
            }
        }
    }
}
