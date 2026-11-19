pragma ComponentBehavior: Bound
// The Deck's Display page (surfaces/deck.md §8 Display): the eDP-1 brightness slider; external
// monitors' brightness when DDC/CI answers (Ddc; hidden otherwise); Night light: a switch, the
// temperature slider 2500–6000 K, the schedule (Sunset to sunrise / Custom / Off) and, for
// Custom, two time fields. Scale and refresh rate stay in hyprland.lua (not here).
// Owner: S5.
import QtQuick
import qs.core
import qs.components
import qs.services
import "js/pages.js" as P
import "../../services/js/levels.js" as L
import "../../services/js/nightlight.js" as NL
import "../bar/js/bar.js" as BarJs

DeckPage {
    id: root

    title: "Display"
    rows: [].concat(Brightness.hasBacklight ? [{ id: "brightness", kind: "slider" }] : [],
                    externals.map(d => ({ id: d.id, kind: "slider" })),
                    [{ id: "nightlight", kind: "switch" }, { id: "temperature", kind: "slider" }, { id: "schedule", kind: "segmented" }],
                    nightLight.schedule === "custom" ? [{ id: "from", kind: "field" }, { id: "to", kind: "field" }] : [])
    summary: ({ externals: externals.map(d => d.id), nightLight: nightLight, available: NightLight.available,
                detecting: Ddc.detecting })

    // The night-light texts (pages.js) and the external monitors' rows.
    readonly property var nightLight: P.nightLight({ active: NightLight.active, temperature: NightLight.temperature, plan: NightLight.plan },
                                                   { schedule: NightLight.schedule },
                                                   NightLight.sunrise && NightLight.sunset ? { sunrise: NightLight.sunrise, sunset: NightLight.sunset } : null)
    // (Ddc display records carry live brightness: the delegates come from externalModel, synced
    // by id, and look their record up, so a slider being dragged is never recreated.)
    readonly property var externals: P.ddcRows(Ddc.displays)
    readonly property ListModel externalModel: ListModel {}
    // The temperature setting and its range (settings schema), the brightness step.
    readonly property int _kelvin: NL.clampTemperature(Config.get("nightLight.temperature"), Tokens.surfaces.deck.temperatureStep)
    readonly property var _range: ({ min: NL.MIN_K, max: NL.MAX_K })
    readonly property int _step: Number(Config.get("brightness.step")) || 5

    function pageKey(event: var): bool {
        const k = event.key, dir = k === Qt.Key_Right ? 1 : k === Qt.Key_Left ? -1 : 0;
        const fine = isShift(event);
        if (focusId === "brightness" && dir !== 0) {
            Brightness.set(Math.max(0.01, Math.min(1, Brightness.brightness + dir * (fine ? 1 : _step) / 100)));
            return true;
        }
        const ext = externals.find(d => d.id === focusId);
        if (ext && dir !== 0) { Ddc.setBrightness(ext.bus, ext.value + dir * (fine ? 1 : _step)); return true; }
        // the switch and the warmth act only with hyprsunset there, as for the mouse (disabled rows)
        if ((focusId === "temperature" || focusId === "nightlight") && !NightLight.available) return focusId === "nightlight" ? (k === Qt.Key_Space || isEnter(event)) : dir !== 0;
        if (focusId === "temperature" && dir !== 0) {
            NightLight.setTemperature(_kelvin + dir * Tokens.surfaces.deck.temperatureStep * (fine ? 1 : 5));
            return true;
        }
        if (focusId === "nightlight" && (k === Qt.Key_Space || isEnter(event))) { NightLight.setActive(!NightLight.active); return true; }
        if (focusId === "schedule" && dir !== 0) { NightLight.setSchedule(stepOption(P.SCHEDULES, NightLight.schedule, dir)); return true; }
        if ((focusId === "from" || focusId === "to") && isEnter(event)) {
            (focusId === "from" ? fromField : toField).forceFocus();
            return true;
        }
        return false;
    }
    // A custom time field's Enter: kept when it is "HH:mm", else the old text comes back.
    // A time field's keys: Enter keeps the time (taken before TextInput's accepted, which would
    // let the key reach the page), Esc puts the setting back and returns the keyboard to the page.
    function _fieldKey(event: var, which: string, text: string): bool {
        if (isEnter(event)) {
            _timeEntered(which, text);
            return true;
        }
        if (event.key !== Qt.Key_Escape) return false;
        (which === "from" ? fromField : toField).text = String(Config.get("nightLight." + which) || "");
        root.forceActiveFocus();
        return true;
    }
    function _timeEntered(which: string, text: string): void {
        const t = text.trim();
        if (NL.parseTime(t) < 0) {
            (which === "from" ? fromField : toField).text = String(Config.get("nightLight." + which) || "");
            return;
        }
        if (which === "from") NightLight.setTimes(t, String(Config.get("nightLight.to")));
        else NightLight.setTimes(String(Config.get("nightLight.from")), t);
    }
    onExternalsChanged: BarJs.syncIds(externalModel, externals.map(d => d.id), "rid")
    onActiveChanged: if (active) Ddc.detect()
    Component.onCompleted: BarJs.syncIds(externalModel, externals.map(d => d.id), "rid")

    component SectionTitle: Label {
        x: Tokens.padRowH
        height: implicitHeight + Tokens.s5
        verticalAlignment: Text.AlignBottom
        bottomPadding: Tokens.s2
        type: "micro"
        ink: "meta"
    }
    component LabelledSlider: Item {
        id: ls
        property string label: ""
        property bool keyboardFocus: false
        property alias slider: inner
        height: Tokens.surfaces.deck.sliderHeight
        Label {
            id: name
            x: Tokens.padRowH
            width: Tokens.s10 * 2
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            ink: "sec"
            text: ls.label
        }
        Slider {
            id: inner
            anchors.left: name.right
            anchors.leftMargin: Tokens.s4
            anchors.right: parent.right
            anchors.rightMargin: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            accessibleName: ls.label
            keyboardFocus: ls.keyboardFocus
        }
    }

    SectionTitle { text: "Brightness"; visible: Brightness.hasBacklight || root.externals.length > 0 }
    LabelledSlider {
        objectName: "row:brightness"
        width: parent ? parent.width : 0
        visible: Brightness.hasBacklight
        label: "Built-in"
        keyboardFocus: root.keyboardNav && root.focusId === "brightness"
        slider.from: 1
        slider.to: 100
        slider.step: root._step
        slider.value: Math.max(1, Math.round(Brightness.brightness * 100))
        slider.glyph: L.brightnessGlyph(Brightness.brightness).glyph
        slider.valueText: String(Math.max(1, Math.round(Brightness.brightness * 100)))
        slider.onMoved: value => Brightness.set(value / 100)
    }
    Repeater {
        model: root.externalModel
        delegate: LabelledSlider {
            id: ext
            required property string rid
            readonly property var record: root.externals.find(d => d.id === rid) || null
            objectName: "row:" + rid
            width: parent ? parent.width : 0
            label: record ? record.name : ""
            keyboardFocus: root.keyboardNav && root.focusId === rid
            slider.from: 0
            slider.to: 100
            slider.step: root._step
            slider.value: record ? record.value : 0
            slider.glyph: L.brightnessGlyph(record ? record.value / 100 : 0).glyph
            slider.valueText: record ? String(record.value) : "—"
            slider.onMoved: value => { if (ext.record) Ddc.setBrightness(ext.record.bus, value); }
        }
    }
    SectionTitle { text: "Night light" }
    ListRow {
        id: nlRow
        objectName: "row:nightlight"
        width: parent ? parent.width : 0
        glyph: "nightlight"
        title: "Night light"
        subtitle: NightLight.available ? root.nightLight.state + (root.nightLight.sun !== "" && NightLight.schedule === "sunset" ? " · " + root.nightLight.sun : "")
                                       : "hyprsunset is not running"
        enabled: NightLight.available
        onActivated: NightLight.setActive(!NightLight.active)
        FocusRing {
            target: nlRow
            targetRadius: Tokens.rowRadius
            shown: root.keyboardNav && root.focusId === "nightlight"
        }
        Switch {
            anchors.right: parent.right
            anchors.rightMargin: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            checked: NightLight.active
            accessibleName: "Night light"
            onToggled: on => NightLight.setActive(on)
        }
    }
    LabelledSlider {
        objectName: "row:temperature"
        width: parent ? parent.width : 0
        label: "Warmth"
        enabled: NightLight.available
        keyboardFocus: root.keyboardNav && root.focusId === "temperature"
        // warmer to the right: the slider runs over the negated temperature
        slider.from: -root._range.max
        slider.to: -root._range.min
        slider.step: Tokens.surfaces.deck.temperatureStep
        slider.value: -root._kelvin
        slider.glyph: "thermostat"
        slider.valueText: root._kelvin + " K"
        slider.onMoved: value => NightLight.setTemperature(-value)
    }
    Item {
        objectName: "row:schedule"
        width: parent ? parent.width : 0
        height: schedule.implicitHeight + Tokens.s4
        Segmented {
            id: schedule
            x: Tokens.padRowH
            anchors.verticalCenter: parent.verticalCenter
            options: P.SCHEDULES
            value: NightLight.schedule
            keyboardFocus: root.keyboardNav && root.focusId === "schedule"
            onSelected: value => NightLight.setSchedule(value)
        }
    }
    Row {
        x: Tokens.padRowH
        spacing: Tokens.gapDrawerItem
        visible: NightLight.schedule === "custom"
        Field {
            id: fromField
            objectName: "row:from"
            width: Tokens.s10 * 2
            placeholder: "From"
            text: String(Config.get("nightLight.from") || "")
            keyFilter: event => root._fieldKey(event, "from", fromField.text)
            FocusRing { target: fromField; targetRadius: Tokens.field.radius; shown: root.keyboardNav && root.focusId === "from" }
        }
        Label { anchors.verticalCenter: parent.verticalCenter; ink: "meta"; text: "to" }
        Field {
            id: toField
            objectName: "row:to"
            width: Tokens.s10 * 2
            placeholder: "To"
            text: String(Config.get("nightLight.to") || "")
            keyFilter: event => root._fieldKey(event, "to", toField.text)
            FocusRing { target: toField; targetRadius: Tokens.field.radius; shown: root.keyboardNav && root.focusId === "to" }
        }
    }
    Label {
        x: Tokens.padRowH
        visible: NightLight.schedule === "sunset" && root.nightLight.sun === ""
        ink: "faint"
        text: "Set a location in Settings for sunset times"
    }
}
