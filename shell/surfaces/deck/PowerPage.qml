pragma ComponentBehavior: Bound
// The Deck's Power page (surfaces/deck.md §8 Power): the battery (percentage, state, time left,
// energy rate, health, cycles when reported), the profile (Power saver / Balanced / Performance),
// idle (lock after, screen off after: the same settings as the settings window) and the lid
// ("When the lid closes": Lock / Suspend).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P

DeckPage {
    id: root

    title: "Power"
    rows: [{ id: "profile", kind: "segmented" }].concat(steppers.map(s => ({ id: s.key, kind: "stepper" })), [{ id: "lid", kind: "segmented" }])
    summary: ({ battery: batteryRows, profiles: profileOptions.map(o => o.value), profile: Power.profile,
                steppers: steppers.map(s => ({ key: s.key, minutes: s.minutes })), lid: lidAction })

    // Battery details (pages.js) and the two idle steppers.
    readonly property var batteryRows: P.batteryRows({ present: Power.hasBattery, percentage: Power.percentage, charging: Power.charging,
                                                       timeToEmpty: Power.timeToEmpty, timeToFull: Power.timeToFull }, Power.details)
    readonly property var steppers: {
        const idle = { dimAfter: Number(Config.get("idle.dimAfter")) || 0, lockAfter: Number(Config.get("idle.lockAfter")) || 0,
                       screenOffAfter: Number(Config.get("idle.screenOffAfter")) || 0 };
        return [P.idleStepper("idle.lockAfter", "Lock after", idle.lockAfter, idle),
                P.idleStepper("idle.screenOffAfter", "Screen off after", idle.screenOffAfter, idle)];
    }
    // The profile's segments (pages.js profileOptions: Performance only when offered; none while
    // the daemon is missing) and the lid's (pages.js LID_ACTIONS, power.lidAction).
    readonly property var profileOptions: P.profileOptions(Power.profiles, Power.profilesAvailable)
    readonly property string lidAction: String(Config.get("power.lidAction") || "lock")

    function pageKey(event: var): bool {
        const k = event.key, dir = k === Qt.Key_Right ? 1 : k === Qt.Key_Left ? -1 : 0;
        if (dir === 0) return false;
        if (focusId === "profile") {
            if (profileOptions.length > 0) Power.setProfile(stepOption(profileOptions, Power.profile, dir));
            return true;
        }
        if (focusId === "lid") { Config.set("power.lidAction", stepOption(P.LID_ACTIONS, lidAction, dir)); return true; }
        const s = steppers.find(x => x.key === focusId);
        if (s) {
            const next = P.stepIdle(s.steps, s.minutes, dir);
            if (next !== s.minutes) _idleChanged(s.key, next);
            return true;
        }
        return false;
    }
    // An idle stepper changed (minutes; 0 never) → its setting in seconds.
    function _idleChanged(key: string, minutes: int): void {
        const err = Config.set(key, minutes * 60);
        if (err) Log.info("surface.deck", key + ": " + err);
    }
    onActiveChanged: if (active) Power.refreshDaemon()

    component SectionTitle: Label {
        x: Tokens.padRowH
        height: implicitHeight + Tokens.s5
        verticalAlignment: Text.AlignBottom
        bottomPadding: Tokens.s2
        type: "micro"
        ink: "meta"
    }

    SectionTitle { text: "Battery"; visible: root.batteryRows.length > 0 }
    Repeater {
        model: root.batteryRows
        delegate: Item {
            required property var modelData
            width: parent ? parent.width : 0
            height: Tokens.listRow.height - Tokens.s4
            Label { x: Tokens.padRowH; anchors.verticalCenter: parent.verticalCenter; ink: "sec"; text: parent.modelData.label }
            Label {
                anchors.right: parent.right
                anchors.rightMargin: Tokens.padRowH
                anchors.verticalCenter: parent.verticalCenter
                tabular: true
                text: parent.modelData.value
            }
        }
    }
    SectionTitle { text: "Power profile" }
    Item {
        objectName: "row:profile"
        width: parent ? parent.width : 0
        height: profile.visible ? profile.implicitHeight + Tokens.s4 : noDaemon.implicitHeight + Tokens.s4
        Segmented {
            id: profile
            x: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            visible: root.profileOptions.length > 0
            options: root.profileOptions
            value: Power.profile
            keyboardFocus: root.keyboardNav && root.focusId === "profile"
            onSelected: value => Power.setProfile(value)
        }
        Label {
            id: noDaemon
            x: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            visible: !profile.visible
            ink: "faint"
            text: "Power profiles daemon is not running"
        }
    }
    SectionTitle { text: "When idle" }
    Repeater {
        model: root.steppers
        delegate: StepperRow {
            required property var modelData
            objectName: "row:" + modelData.key
            width: parent ? parent.width : 0
            label: modelData.label
            value: modelData.minutes
            valueText: modelData.text
            steps: modelData.steps
            keyboardFocus: root.keyboardNav && root.focusId === modelData.key
            onChanged: value => root._idleChanged(modelData.key, value)
        }
    }
    SectionTitle { text: "When the lid closes" }
    Item {
        objectName: "row:lid"
        width: parent ? parent.width : 0
        height: lid.implicitHeight + Tokens.s4
        Segmented {
            id: lid
            x: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            options: P.LID_ACTIONS
            value: root.lidAction
            keyboardFocus: root.keyboardNav && root.focusId === "lid"
            onSelected: value => Config.set("power.lidAction", value)
        }
    }
}
