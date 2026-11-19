pragma ComponentBehavior: Bound
// The Deck's Wi-Fi page (surfaces/deck.md §8 Wi-Fi): the radio switch; the current network first
// (expands to IP, speed, Forget, Share as a QR code, Disconnect), known networks in range, other
// networks by strength, "Other…" for a hidden one; a secured unknown network expands into a
// password row; enterprise networks open the network settings. Scans on open and every
// deck.wifiScanIntervalMs while it shows. VPNs at the bottom with switches.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P
import "js/qr.js" as Q
import "../bar/js/bar.js" as BarJs

DeckPage {
    id: root

    title: "Wi-Fi"
    hasSwitch: true
    switchName: "Wi-Fi"
    switchOn: Network.wifiEnabled
    switchReason: !Network.available ? "NetworkManager is not running" : !Network.hasWifi ? "No Wi-Fi adapter"
                : !Network.wifiHardwareEnabled ? "Blocked by hardware switch" : ""
    note: Network.scanning ? "Scanning" : ""
    rows: P.pageRows(true, sections, vpnRows.map(v => ({ id: v.id, kind: "row" })))
    // Never the password or the share payload (phase 6 invariant 3).
    summary: ({ expanded: expanded ? expanded.id : "", mode: expanded ? expanded.mode : "", scanning: Network.scanning,
                rows: sections.map(s => ({ id: s.id, rows: s.rows.map(r => r.id) })), vpns: vpnRows.map(v => v.id),
                attempt: Network.attempt ? { ssid: Network.attempt.ssid, phase: Network.attempt.phase, error: Network.attempt.error } : null })

    // The list (pages.js Wi-Fi sections) and the VPN rows.
    readonly property var sections: Network.wifiEnabled && Network.hasWifi ? P.wifiSections(Network.networks, Network.attempt) : []
    readonly property var vpnRows: P.vpnRows(Network.vpns)
    // The expanded row (pages.js expansion), or null.
    property var expanded: null
    // The QR payload of the share view ("" while the password is read, "-" none); held only while
    // the share view shows.
    property string sharePayload: ""
    // Row ids in the list model (section titles "title:<id>", rows, VPN rows), stable across list
    // changes (delegates keep their state: a typed password, a drag).
    readonly property ListModel rowModel: ListModel {}

    function pageKey(event: var): bool {
        if (event.key === Qt.Key_Escape) {
            if (!expanded) return false;
            _collapse();
            return true;
        }
        // the expanded current network: ← → over its buttons, Enter presses (share: Enter is Done)
        if (expanded && expanded.id === focusId && (expanded.mode === "details" || expanded.mode === "share")) {
            const row = rowItem(focusId);
            let net = null;
            for (let i = 0; row && i < row.children.length; i++) if (row.children[i] instanceof NetworkRow) net = row.children[i] as NetworkRow;
            if (net && (event.key === Qt.Key_Left || event.key === Qt.Key_Right) && expanded.mode === "details") {
                net.buttonFocus = Math.max(0, Math.min(2, net.buttonFocus + (event.key === Qt.Key_Right ? 1 : -1)));
                return true;
            }
            if (net && isEnter(event) && (net.buttonFocus >= 0 || expanded.mode === "share")) { net.pressButton(); return true; }
        }
        // the expanded enterprise row: Enter opens the network settings (its one button)
        if (expanded && expanded.id === focusId && expanded.mode === "enterprise" && isEnter(event)) {
            Network.openSettings();
            _collapse();
            return true;
        }
        const vpn = vpnRows.find(v => v.id === focusId);
        if (vpn && (isEnter(event) || event.key === Qt.Key_Space)) { _vpnToggled(vpn.name, !vpn.active); return true; }
        if (isEnter(event) && focusId !== "" && focusId !== "switch") { _rowClicked(focusId); return true; }
        return false;
    }
    // A row clicked (pages.js wifiClick decides).
    function _rowClicked(id: string): void {
        const row = _row(id);
        if (!row) return;
        const what = P.wifiClick(row, expanded);
        if (what === "collapse") { _collapse(); return; }
        if (what === "connect") {
            _collapse();
            Network.connect(row.ssid, "");
            return;
        }
        if (Network.attempt && Network.attempt.phase === "failed") Network.clearAttempt();
        sharePayload = "";
        expanded = { id: id, mode: what };
        if (what === "details") Network.refreshDetails();
    }
    function _connect(ssid: string, password: string): void {
        if (expanded && expanded.mode === "hidden") Network.connectHidden(ssid, password);
        else Network.connect(ssid, password);
    }
    // The share view: the active connection's secret read through nmcli, made a QR payload here.
    function _share(): void {
        if (!expanded) return;
        expanded = { id: expanded.id, mode: "share" };
        sharePayload = "";
        Network.shareInfo(info => {
            if (!root.expanded || root.expanded.mode !== "share") return;
            let payload = "-";
            try { if (info) payload = Q.wifiPayload(info.ssid, info.security, info.password, info.hidden); }
            catch (e) { Log.info("surface.deck", "share: " + e.message); }
            root.sharePayload = payload;
        });
    }
    function _collapse(): void {
        expanded = null;
        sharePayload = "";
        Network.clearAttempt();
    }
    function _vpnToggled(name: string, on: bool): void {
        if (on) Network.connectVpn(name);
        else Network.disconnectVpn(name);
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
        if (vpnRows.length > 0) ids.push("title:vpn");
        for (const v of vpnRows) ids.push(v.id);
        return ids;
    }
    function _title(id: string): string {
        if (id === "title:vpn") return "VPN";
        const s = sections.find(x => "title:" + x.id === id);
        return s ? s.title : "";
    }

    onSectionsChanged: {
        BarJs.syncIds(rowModel, _ids(), "rid");
        if (expanded && !_row(expanded.id)) _collapse();
    }
    onVpnRowsChanged: BarJs.syncIds(rowModel, _ids(), "rid")
    onActiveChanged: {
        Network.setScanning(monitorName, active);
        if (active) Network.refreshVpns();
    }
    onSwitchToggled: on => Network.setWifiEnabled(on)
    Component.onCompleted: BarJs.syncIds(rowModel, _ids(), "rid")
    Component.onDestruction: Network.setScanning(monitorName, false)
    // A password or hidden network that connected collapses (the row is the current one now).
    Connections {
        target: Network
        function onAttemptChanged(): void {
            if (!Network.attempt && root.expanded && (root.expanded.mode === "password" || root.expanded.mode === "hidden"))
                root.expanded = null;
        }
    }

    Label {
        x: Tokens.padRowH
        width: parent ? parent.width - 2 * Tokens.padRowH : 0
        visible: root.sections.length === 0
        wrapMode: Text.WordWrap
        ink: "meta"
        text: root.switchReason !== "" ? root.switchReason : "Wi-Fi is off"
    }
    Repeater {
        model: root.rowModel
        delegate: Item {
            id: entry
            required property string rid
            readonly property bool isTitle: rid.indexOf("title:") === 0
            readonly property bool isVpn: rid.indexOf("vpn:") === 0
            readonly property var record: isTitle ? null : isVpn ? (root.vpnRows.find(v => v.id === rid) || null) : root._row(rid)
            // The last network record (a row that leaves keeps its text while the list changes); a
            // blank one on a title or VPN row.
            property var held: ({ id: "", ssid: "", label: "", glyph: "", secure: false, subtitle: "", current: false, kind: "network", enterprise: false })
            onRecordChanged: if (record && !isVpn) held = record
            objectName: "row:" + rid
            width: parent ? parent.width : 0
            height: isTitle ? titleLabel.height : isVpn ? vpnRow.height : network.implicitHeight
            Label {
                id: titleLabel
                visible: entry.isTitle
                x: Tokens.padRowH
                height: visible ? implicitHeight + Tokens.s5 : 0
                verticalAlignment: Text.AlignBottom
                bottomPadding: Tokens.s2
                type: "micro"
                ink: "meta"
                text: root._title(entry.rid)
            }
            ListRow {
                id: vpnRow
                visible: entry.isVpn
                width: parent.width
                height: visible ? implicitHeight : 0
                glyph: entry.isVpn && entry.record ? entry.record.glyph : ""
                title: entry.isVpn && entry.record ? entry.record.name : ""
                onActivated: if (entry.record) root._vpnToggled(entry.record.name, !entry.record.active)
                FocusRing {
                    target: vpnRow
                    targetRadius: Tokens.rowRadius
                    shown: root.keyboardNav && root.focusId === entry.rid
                }
                Switch {
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.padRowH
                    anchors.verticalCenter: parent.verticalCenter
                    checked: entry.isVpn && !!entry.record && entry.record.active
                    accessibleName: vpnRow.title
                    onToggled: on => { if (entry.record) root._vpnToggled(entry.record.name, on); }
                }
            }
            NetworkRow {
                id: network
                visible: !entry.isTitle && !entry.isVpn
                width: parent.width
                record: !entry.isVpn && entry.record ? entry.record : entry.held
                mode: root.expanded && root.expanded.id === entry.rid ? root.expanded.mode : ""
                attempt: Network.attempt && entry.record && (entry.rid === "hidden" ? Network.attempt.hidden
                         : !Network.attempt.hidden && Network.attempt.ssid === entry.record.ssid) ? Network.attempt : null
                details: Network.details
                sharePayload: root.expanded && root.expanded.id === entry.rid ? root.sharePayload : ""
                keyboardFocus: root.keyboardNav && root.focusId === entry.rid
                onActivated: root._rowClicked(entry.rid)
                onConnectRequested: (ssid, password) => root._connect(ssid, password)
                onForgetRequested: { const s = network.record.ssid; root._collapse(); Network.forget(s); }
                onShareRequested: root._share()
                onDisconnectRequested: { const s = network.record.ssid; root._collapse(); Network.disconnect(s); }
                onSettingsRequested: { Network.openSettings(); root._collapse(); }
                onCollapseRequested: root._collapse()
            }
        }
    }
}
