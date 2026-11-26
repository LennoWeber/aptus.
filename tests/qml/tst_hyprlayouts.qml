// The Hypr service with doubles. The layout OSD after a shell start (wave-2 review of S3, finding
// 3): Hypr reads every keyboard's layout at start (`hyprctl -j devices`), so the first switch per
// keyboard shows the OSD and the start itself shows none. The close guard (wave-3 simplify, P-09):
// a window's capture source is null before its close is dispatched. Hypr.qml is a Quickshell
// Singleton: the test loads its text as an Item (as tst_theme does) with Quickshell.Hyprland, Apps
// and Paths replaced by the doubles below.
import QtQuick
import QtTest
import qs.core
import "../../shell/services/js/hypr.js" as H

TestCase {
    id: testCase
    name: "hyprlayouts"

    // Quickshell.Hyprland's singleton as far as Hypr reads it at start: no monitors, workspaces
    // or windows, no events.
    QtObject {
        id: fakeHyprland
        property var focusedMonitor: null
        property var activeToplevel: null
        readonly property QtObject monitors: QtObject { property var values: [] }
        readonly property QtObject workspaces: QtObject { property var values: [] }
        readonly property QtObject toplevels: QtObject { property var values: [] }
        signal rawEvent(var event)
        // every dispatch with what the probe's capture source was at that moment
        property var dispatched: []
        function dispatch(request: string): void { dispatched = dispatched.concat([{ request: request, source: probe.source }]); }
        function refreshMonitors(): void {}
        function refreshWorkspaces(): void {}
        function refreshToplevels(): void {}
    }
    readonly property var hyprland: fakeHyprland
    // A capture's binding, as a ScreencopyView has it (set per test).
    QtObject {
        id: probe
        property var source: null
    }
    // Two toplevels as Quickshell lists them (bare addresses; `wayland` the capture handle).
    readonly property QtObject handleA: QtObject {}
    readonly property QtObject handleB: QtObject {}
    function toplevels(): var {
        return [{ address: "a1", wayland: handleA, title: "a", lastIpcObject: { address: "0xa1" } },
                { address: "b2", wayland: handleB, title: "b", lastIpcObject: { address: "0xb2" } }];
    }
    readonly property var apps: ({ idFor: cls => "", nameFor: cls => String(cls) })
    property var hypr: null
    property var proc: null

    readonly property string devices: JSON.stringify({
        mice: [],
        keyboards: [
            { address: "0x1", name: "at-translated-set-2-keyboard", layout: "us,de", active_keymap: "English (US)", main: true },
            { address: "0x2", name: "wtype", layout: "", active_keymap: "error", main: false },
            { address: "0x3", name: "usb-keyboard", layout: "de", active_keymap: "German", main: false }
        ]
    })

    function load(): var {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../../shell/services/Hypr.qml"), false);
        xhr.send();
        const text = xhr.responseText.replace("pragma Singleton\n", "").replace("import Quickshell\n", "")
            .replace("import Quickshell.Hyprland\n", "").replace(/\nSingleton \{/, "\nItem {")
            .replace(/import "js\//g, 'import "../../shell/services/js/')
            .replace("event: HyprlandEvent", "event: var")
            .replace('Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")', '""')
            .replace("model: Hyprland.toplevels", "model: []")
            .replace(/\bHyprland\b/g, "testCase.hyprland")
            .replace(/\bApps\./g, "testCase.apps.")
            .replace(/\bPaths\.workspacesState\b/g, '""');
        return Qt.createQmlObject(text, testCase, "Hypr.qml");
    }
    function init() {
        SurfaceManager.locked = false;
        SurfaceManager.syncMonitors(["A"]);
        SurfaceManager.activeMonitor = "A";
        hypr = load();
        proc = hypr.resources.find(o => o.command !== undefined && o.command[0] === "hyprctl") || null;
    }
    function cleanup() {
        probe.source = null;
        fakeHyprland.toplevels.values = [];
        fakeHyprland.dispatched = [];
        hypr.destroy();
        hypr = proc = null;
        for (const e of SurfaceManager.monitors["A"].passive.slice()) SurfaceManager.dismiss(e.id, "A");
    }
    function layoutOsds(): var {
        return SurfaceManager.monitors["A"].passive.filter(e => e.kind === "osd" && e.payload.kind === "layout");
    }
    // hyprctl's answer (devicesProc is a Run).
    function answer(text: string): void {
        proc.finished(text, "", 0);
    }

    function test_devices_give_each_keyboards_layout() {
        compare(H.layoutsFromDevices(devices), { layouts: { "at-translated-set-2-keyboard": "English (US)", "usb-keyboard": "German" },
                                                 main: "English (US)", capsLock: false });
        compare(H.layoutsFromDevices("not json"), { layouts: {}, main: "", capsLock: false });
        compare(H.layoutsFromDevices('{"keyboards": [{"name": 3}]}'), { layouts: {}, main: "", capsLock: false });
    }

    function test_the_first_switch_after_a_start_shows_the_osd() {
        verify(proc !== null, "Hypr asks for the devices at start");
        compare(proc.command, ["hyprctl", "-j", "devices"]);
        verify(proc.running);
        answer(devices);
        compare(layoutOsds().length, 0, "the start shows none");
        compare(hypr.layout, "English (US)");
        hypr._onLayout("at-translated-set-2-keyboard,English (US)");       // the same layout: no change
        compare(layoutOsds().length, 0);
        hypr._onLayout("at-translated-set-2-keyboard,German");
        compare(layoutOsds().length, 1, "the first switch shows the OSD");
        compare(layoutOsds()[0].payload.value, "German");
        hypr._onLayout("wtype,English (US)");                               // another keyboard becoming active
        compare(layoutOsds()[0].payload.value, "German");
    }

    function test_an_event_before_the_answer_stays() {
        verify(proc !== null);
        hypr._onLayout("usb-keyboard,English (US)");                         // newer than the devices' answer
        answer(devices);
        hypr._onLayout("usb-keyboard,English (US)");
        compare(layoutOsds().length, 0);
        hypr._onLayout("usb-keyboard,German");
        compare(layoutOsds().length, 1);
    }

    function test_a_closing_window_is_not_captured() {
        fakeHyprland.toplevels.values = toplevels();
        probe.source = Qt.binding(() => testCase.hypr ? testCase.hypr.captureSource("0xa1") : null);
        compare(probe.source, handleA);
        compare(hypr.captureSource("0xb2"), handleB);
        compare(hypr.captureSource("0xc3"), null, "an unknown window");
        compare(hypr.captureSource(""), null);
        hypr.closeWindow("0xa1");
        compare(fakeHyprland.dispatched.length, 1);
        compare(fakeHyprland.dispatched[0].source, null, "the capture stopped before the close was dispatched");
        compare(probe.source, null);
        compare(hypr.captureSource("0xb2"), handleB, "other windows stay captured");
        hypr.killWindow("0xb2");
        compare(hypr.captureSource("0xb2"), null);
    }
    function test_the_mark_goes_with_the_window_or_after_the_guard() {
        fakeHyprland.toplevels.values = toplevels();
        hypr.closeWindow("0xa1");
        hypr.closeWindow("0xb2");
        // the window went: its mark leaves a turn after `closewindow`
        fakeHyprland.toplevels.values = toplevels().slice(1);
        hypr._onCloseWindow("a1");
        tryVerify(() => hypr._closing["0xa1"] === undefined);
        compare(hypr.captureSource("0xa1"), null, "gone: nothing to capture");
        compare(hypr.captureSource("0xb2"), null, "still closing");
        // a window that stays is captured again after the guard
        hypr._closing = H.markClosing({}, "0xb2", Date.now() - Tokens.surfaces.overview.closeGuardMs);
        hypr._sweepClosing();
        compare(hypr.captureSource("0xb2"), handleB);
    }
    function test_close_marks() {
        const m = H.markClosing({}, "0xa", 100);
        compare(m, { "0xa": 100 });
        verify(H.sweepClosing(m, 200, 1000, a => true) === m, "unchanged: the same object");
        compare(H.sweepClosing(m, 1100, 1000, a => true), {});
        compare(H.sweepClosing(m, 200, 1000, a => false), {});
    }
}
