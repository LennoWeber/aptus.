pragma ComponentBehavior: Bound
// Spotlight's field (surfaces/spotlight.md §2): 52 high, `sunken`, radius 12; the `search` glyph 20
// at 16 px; the scope chip (a `raised` pill with glyph and name, M-12) before the query; the query
// in `field` type; the placeholder in `ink.faint`; a caret that blinks from 300 ms after open
// (1.06 s period, solid while typing; M-09). It owns the TextInput that has focus from the
// first frame, and hands every key to Spotlight first (keyPressed), so navigation, Enter and the
// Esc ladder stay in one place.
import QtQuick
import qs.core
import qs.components

Item {
    id: root

    // The query text (without the scope prefix). Spotlight sets it (args, rewrites); the user's
    // edits arrive as edited().
    readonly property string text: input.text
    // The selected text ("" none: Ctrl+C then copies the selected row, not the selection), and
    // whether the caret is at the end (Delete there removes a clipboard row).
    readonly property string selectedText: input.selectedText
    readonly property bool cursorAtEnd: input.cursorPosition === input.text.length
    // The active scope ("" none) and its chip's look.
    property string scope: ""
    property string chipLabel: ""
    property string chipGlyph: ""
    property string placeholder: "Search apps, files, actions…"
    // M-09 choreography: `typed` skips the placeholder's rise.
    property bool typed: false
    // The caret blinks (false while typing and before 300 ms).
    property bool caretBlinking: false

    // Every key press, before the TextInput sees it; a handler sets event.accepted to consume it.
    signal keyPressed(var event)
    // The text changed by typing, pasting or deleting.
    signal edited(string text)

    readonly property var _t: Tokens.surfaces.spotlight
    readonly property var _font: Tokens.font("field")
    property bool _silent: false
    property bool _caretOn: true

    implicitHeight: _t.fieldHeight

    // Give the TextInput the keyboard focus (Component.onCompleted of Spotlight, after menus).
    function focusField(): void { input.forceActiveFocus(); }
    // Replace the text without emitting edited() (args, rewrites), caret at the end.
    function setText(value: string): void {
        _silent = true;
        input.text = value;
        input.cursorPosition = value.length;
        _silent = false;
    }

    Rectangle {
        anchors.fill: parent
        radius: root._t.fieldRadius
        color: Tokens.sunken
    }
    Glyph {
        id: lead
        x: root._t.fieldGlyphInset
        anchors.verticalCenter: parent.verticalCenter
        name: "search"
        size: root._t.fieldGlyphSize
        colour: Tokens.inkMeta
        opacity: 0
        scale: Motion.reduced ? 1 : root._t.glyphScaleFrom
        // M-09: the glyph fades and scales in between glyphFadeStartMs and glyphFadeEndMs
        SequentialAnimation on opacity {
            running: true
            PauseAnimation { duration: Motion.reduced ? 0 : root._t.glyphFadeStartMs }
            StandardAnimation { to: 1; duration: Motion.reduced ? Motion.reducedCrossfade : root._t.glyphFadeEndMs - root._t.glyphFadeStartMs }
        }
        SequentialAnimation on scale {
            running: !Motion.reduced
            PauseAnimation { duration: root._t.glyphFadeStartMs }
            StandardAnimation { to: 1; duration: root._t.glyphFadeEndMs - root._t.glyphFadeStartMs }
        }
    }
    // The scope chip (M-12): a raised pill that pops in with the snappy spring.
    Rectangle {
        id: chip
        anchors.left: lead.right
        anchors.leftMargin: Tokens.s5
        anchors.verticalCenter: parent.verticalCenter
        height: chipRow.implicitHeight + Tokens.s2 * 2
        width: root.scope !== "" ? chipRow.implicitWidth + Tokens.s4 * 2 : 0
        radius: height / 2
        color: Tokens.raised
        border.color: Tokens.line
        border.width: Tokens.frameLineWidth
        visible: width > 0
        scale: root.scope !== "" ? 1 : Motion.iconSwapScale
        opacity: root.scope !== "" ? 1 : 0

        Behavior on scale {
            enabled: !Motion.reduced
            SnappySpring {}
        }
        Behavior on opacity {
            StandardAnimation { duration: Motion.ms("small", false) }
        }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: Tokens.s2
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                name: root.chipGlyph
                size: Tokens.glyphBar
                colour: Tokens.accent
                visible: root.chipGlyph !== ""
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: root.chipLabel
                type: "micro"
                ink: "sec"
            }
        }
    }
    TextInput {
        id: input
        anchors.left: chip.visible ? chip.right : lead.right
        anchors.leftMargin: chip.visible ? Tokens.s4 : Tokens.s5
        anchors.right: parent.right
        anchors.rightMargin: Tokens.s6
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        color: Tokens.inkMain
        selectionColor: Tokens.selectionBg
        selectedTextColor: Tokens.selectionFg
        selectByMouse: true
        font.family: root._font.family
        font.pixelSize: root._font.pixelSize
        font.weight: root._font.weight
        font.letterSpacing: root._font.letterSpacing
        cursorDelegate: Rectangle {
            width: Tokens.field.caret
            color: Tokens.accent
            visible: input.activeFocus && input.selectedText === "" && (!root.caretBlinking || root._caretOn)
        }
        Accessible.role: Accessible.EditableText
        Accessible.name: root.placeholder

        onTextChanged: {
            if (root._silent) return;
            root.caretBlinking = false;
            root._caretOn = true;
            caretRest.restart();
            root.edited(text);
        }
        Keys.onPressed: event => {
            root.keyPressed(event);
            if (event.accepted) return;
            if (event.key === Qt.Key_Backspace && (event.modifiers & Qt.ControlModifier)) {
                input.clear();
                event.accepted = true;
            }
        }
    }
    Label {
        id: placeholderLabel
        anchors.left: input.left
        anchors.right: input.right
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text === "" && input.preeditText === ""
        text: root.placeholder
        type: "field"
        ink: "faint"
        opacity: root.typed || Motion.reduced ? 1 : 0
        transform: Translate { id: rise; y: root.typed || Motion.reduced ? 0 : root._t.placeholderRise }
        // M-09: the placeholder rises 4 px and fades in between 100 and 260 ms
        ParallelAnimation {
            running: !root.typed && !Motion.reduced
            SequentialAnimation {
                PauseAnimation { duration: root._t.placeholderFadeStartMs }
                StandardAnimation { target: placeholderLabel; property: "opacity"; to: 1; duration: root._t.placeholderFadeEndMs - root._t.placeholderFadeStartMs }
            }
            SequentialAnimation {
                PauseAnimation { duration: root._t.placeholderFadeStartMs }
                StandardAnimation { target: rise; property: "y"; to: 0; duration: root._t.placeholderFadeEndMs - root._t.placeholderFadeStartMs }
            }
        }
    }
    // The caret: solid while typing, blinking from caretStartMs after open and after each pause.
    Timer {
        id: caretRest
        interval: root._t.caretStartMs
        running: true
        onTriggered: root.caretBlinking = !Motion.reduced
    }
    Timer {
        interval: root._t.caretPeriodMs / 2
        repeat: true
        running: root.caretBlinking
        onTriggered: root._caretOn = !root._caretOn
        onRunningChanged: root._caretOn = true
    }
}
