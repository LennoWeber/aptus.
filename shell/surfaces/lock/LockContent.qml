pragma ComponentBehavior: Bound
// The lock surface's content (session.md §1 Look, M-25): the clock at 38 % of the height with
// the date, and on the active monitor the password pill at 62 %, the PAM line, "Caps Lock is on"
// and the bottom row; the OSD (media keys, brightness) at the top while it lasts. Loaded by
// LockSurface from its own file, so a broken content file leaves the built-in pill.
// Owner: S6.
import QtQuick
import qs.core
import qs.components
import qs.services
import qs.surfaces.notch

Item {
    id: root

    // The surface (set by LockSurface once loaded): its monitor, phase and M-25 progress values.
    property LockSurface surface: null

    readonly property var _lock: Tokens.surfaces.lock
    readonly property string _name: surface ? surface.monitorName : ""
    readonly property bool _primary: surface !== null && surface.primary
    readonly property real _out: surface ? surface.out : 0
    readonly property bool _accepted: surface !== null && (surface.phase === "unlocking" || surface.phase === "veil")
    // The newest OSD entry of this monitor (the surface manager lets OSDs through while locked;
    // the Notch behind the lock expires them).
    readonly property var _monitor: SurfaceManager.monitors[_name] || null
    readonly property var _osd: {
        const p = _monitor ? _monitor.passive : [];
        for (let i = p.length - 1; i >= 0; i--) if (p[i].kind === "osd") return p[i];
        return null;
    }
    // Its payload, kept while the OSD fades out.
    property var _osdPayload: ({})
    on_OsdChanged: if (_osd) _osdPayload = _osd.payload

    // The clock's texts, refreshed on the minute boundary.
    property string _time: ""
    property string _date: ""
    function _refresh(): void {
        const now = new Date();
        _time = Format.time(now);
        _date = Format.dateLong(now);
        minute.interval = (60 - now.getSeconds()) * 1000 - now.getMilliseconds() + 20;
        minute.restart();
    }
    Timer { id: minute; onTriggered: root._refresh() }
    Component.onCompleted: _refresh()

    Connections {
        target: root.surface
        function onFocusRequested(): void { pill.forceFocus(); }
    }

    // The clock and the date (every monitor).
    Column {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * root._lock.clockTopFraction - time.height / 2
           + (1 - (root.surface ? root.surface.clockIn : 1)) * Motion.catalogueValue("lock.clockRise")
        opacity: (root.surface ? root.surface.clockIn : 1) * (1 - root._out)
        spacing: Tokens.s4
        Label {
            id: time
            anchors.horizontalCenter: parent.horizontalCenter
            type: "display"
            ink: "main"
            text: root._time
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            type: "title"
            ink: "sec"
            text: root._date
        }
    }

    // The pill and the lines under it (the active monitor only).
    Item {
        id: field
        visible: root._primary
        width: pill.width
        height: pill.height
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * root._lock.pillTopFraction - height / 2
           + (1 - (root.surface ? root.surface.fieldIn : 1)) * Motion.catalogueValue("lock.clockRise")
        opacity: (root.surface ? root.surface.fieldIn : 1) * (1 - root._out)
        LockPill {
            id: pill
            width: implicitWidth
            height: implicitHeight
            focus: true
            user: Session.userName
            busy: Session.authBusy
            accepted: root._accepted
            fingerprint: Session.fingerprint !== "off"
            wrongCount: Session.wrongCount
            onSubmitted: password => Session.submit(password)
        }
        Column {
            anchors.top: pill.bottom
            anchors.topMargin: Tokens.s5
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Tokens.s2
            Label {
                id: pamLine
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, root._lock.pillWidth * 2)
                horizontalAlignment: Text.AlignHCenter
                type: "body"
                ink: Session.authError ? "crit" : "sec"
                text: Session.authMessage
                opacity: text !== "" ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Motion.ms("fade", false); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.enter }
                }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Hypr.capsLock
                type: "body"
                ink: "warn"
                text: "Caps Lock is on"
            }
        }
    }

    // The bottom row (the active monitor only).
    LockStatus {
        visible: root._primary
        opacity: root.surface ? root.surface.fieldIn * (1 - root._out) : 1
        monitorName: root._name
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Tokens.s9
        anchors.rightMargin: Tokens.s9
        anchors.bottomMargin: Tokens.s8
    }

    // The OSD while it lasts (media keys and brightness work while locked, 05 §6).
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Tokens.s9
        width: osd.bulgeWidth
        height: osd.bulgeHeight
        radius: height / 2
        color: Tokens.raised
        opacity: root._osd !== null ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: Motion.ms("fade", root._osd === null); easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.standard }
        }
        Osd {
            id: osd
            anchors.fill: parent
            payload: root._osdPayload
        }
    }
}
