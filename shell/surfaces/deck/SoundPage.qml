pragma ComponentBehavior: Bound
// The Deck's Sound page (surfaces/deck.md §8 Sound): Outputs (a radio list with the device glyph;
// selecting one makes it the default; the default one has a volume slider), Inputs likewise, and
// Apps (one slider per stream playing or recording now: icon, name, slider, mute). Right click on
// a device: its profiles, when it has any. Opened from the microphone slider: at Inputs.
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P

DeckPage {
    id: root

    title: "Sound"
    rows: P.pageRows(false, [{ rows: model.outputs }, { rows: model.inputs }, { rows: model.apps }], [])
    summary: ({ outputs: model.outputs.map(r => r.id), inputs: model.inputs.map(r => r.id), apps: model.apps.map(r => r.id),
                startAt: startAt })

    // The page (pages.js sound): outputs, inputs, apps. The rows' delegates come from the id
    // models (IdModel; a record carries live volumes, so a rebuilt list must not recreate a
    // slider being dragged); each delegate looks its record up by id.
    readonly property var model: P.sound(Audio.sinks, Audio.sources, Audio.streams)
    readonly property IdModel outputModel: IdModel { ids: root.model.outputs.map(r => r.id) }
    readonly property IdModel inputModel: IdModel { ids: root.model.inputs.map(r => r.id) }
    readonly property IdModel appModel: IdModel { ids: root.model.apps.map(r => r.id) }
    // Scroll to Inputs when opened from the microphone slider (the Deck's args { page: "sound",
    // startAt: "inputs" }; a status item's `section` is the main view's, never a page's).
    readonly property string startAt: pageArgs && pageArgs.startAt === "inputs" ? "inputs" : ""

    function pageKey(event: var): bool {
        const r = _record(focusId);
        if (!r) return false;
        const k = event.key;
        if (isEnter(event) && isShift(event)) {
            const it = rowItem(focusId);
            if (it && r.hasProfiles) _deviceMenu(r, it.width / 2, Tokens.listRow.height, it);
            return true;
        }
        if (isEnter(event) || k === Qt.Key_Space) {
            if (r.id.indexOf("stream:") === 0) Audio.setStreamMuted(r.nodeId, !r.muted);
            else _select(r);
            return true;
        }
        if (k === Qt.Key_M) { _mute(r); return true; }
        if (k === Qt.Key_Left || k === Qt.Key_Right) {
            const fine = isShift(event) ? 1 : Audio.stepPercent;
            const max = r.id.indexOf("sink:") === 0 ? Audio.maxPercent : Tokens.surfaces.osd.volumeMax;
            const v = Math.max(0, Math.min(max / 100, r.volume + (k === Qt.Key_Right ? fine : -fine) / 100));
            if (r.id.indexOf("stream:") === 0) Audio.setStreamVolume(r.nodeId, v);
            else Audio.setDeviceVolume(r.nodeId, v);
            return true;
        }
        return false;
    }
    // A device's profile menu (loads the profiles first).
    function _deviceMenu(row: var, x: real, y: real, item: Item): void {
        const dev = (row.id.indexOf("sink:") === 0 ? Audio.sinks : Audio.sources).find(d => d.id === row.nodeId);
        if (!dev || dev.deviceId < 0) return;
        const p = item.mapToItem(root, x, y);
        Audio.loadDeviceProfiles(dev.deviceId, profiles => {
            if (profiles.length === 0) return;
            root.openMenu(P.profileMenu(profiles), p.x, p.y, m => Audio.setDeviceProfile(dev.deviceId, Number(String(m.id).substring(8))));
        });
    }
    function _select(r: var): void {
        if (r.id.indexOf("sink:") === 0) Audio.setDefaultSink(r.nodeId);
        else if (r.id.indexOf("source:") === 0) Audio.setDefaultSource(r.nodeId);
    }
    function _mute(r: var): void {
        if (r.id.indexOf("stream:") === 0) Audio.setStreamMuted(r.nodeId, !r.muted);
        else Audio.setDeviceMuted(r.nodeId, !r.muted);
    }
    function _record(id: string): var {
        return model.outputs.find(r => r.id === id) || model.inputs.find(r => r.id === id) || model.apps.find(r => r.id === id) || null;
    }
    onActiveChanged: if (active && startAt === "inputs") Qt.callLater(() => root.ensureVisible("inputs"))

    // A device row of Output or Input (its record by id, kept when it leaves: no self-referencing
    // binding, undefined on removal).
    component DeviceEntry: AudioDeviceRow {
        id: entry
        required property string rid
        readonly property var found: root._record(rid)
        objectName: "row:" + rid
        width: parent ? parent.width : 0
        onFoundChanged: if (found) record = found
        Component.onCompleted: if (found) record = found
        step: Audio.stepPercent
        keyboardFocus: root.keyboardNav && root.focusId === rid
        onSelected: root._select(record)
        onVolumeMoved: v => Audio.setDeviceVolume(record.nodeId, v)
        onMuteToggled: root._mute(record)
        onMenuRequested: (x, y) => root._deviceMenu(record, x, y, entry)
    }
    component Empty: Label {
        x: Tokens.padRowH
        height: implicitHeight + Tokens.s4
        verticalAlignment: Text.AlignVCenter
        ink: "faint"
    }

    SectionTitle { text: "Output" }
    Empty { visible: root.model.outputs.length === 0; text: Audio.ready ? "No output device" : "Sound is not available" }
    Repeater {
        model: root.outputModel
        delegate: DeviceEntry { maxPercent: Audio.maxPercent }
    }
    SectionTitle { objectName: "row:inputs"; text: "Input" }
    Empty { visible: root.model.inputs.length === 0; text: "No input device" }
    Repeater {
        model: root.inputModel
        delegate: DeviceEntry {}
    }
    SectionTitle { text: "Apps" }
    Empty { visible: root.model.apps.length === 0; text: "No app is playing or recording" }
    Repeater {
        model: root.appModel
        delegate: StreamRow {
            id: stream
            required property string rid
            objectName: "row:" + rid
            width: parent ? parent.width : 0
            // the record by id, kept when it leaves (no self-referencing binding: undefined on removal)
            readonly property var found: root._record(rid)
            onFoundChanged: if (found) record = found
            Component.onCompleted: if (found) record = found
            step: Audio.stepPercent
            keyboardFocus: root.keyboardNav && root.focusId === rid
            onVolumeMoved: v => Audio.setStreamVolume(record.nodeId, v)
            onMuteToggled: Audio.setStreamMuted(record.nodeId, !record.muted)
        }
    }
}
