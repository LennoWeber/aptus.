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

    // TODO(phase): a TextInput (Tokens.font('field'), ink.main, selectionColor accent wash)
    //   inside a sunken Rectangle (fieldRadius); the search Glyph (fieldGlyphSize, at
    //   fieldGlyphInset); the chip (raised pill: Glyph + Label micro, M-12: scale/opacity with
    //   SnappySpring) before the input; the placeholder Label (ink.faint) when text is empty.
    // The query text (without the scope prefix). Spotlight sets it (args, rewrites); the user's
    // edits arrive as edited().
    property string text: ""
    // The active scope ("" none) and its chip's look.
    property string scope: ""
    property string chipLabel: ""
    property string chipGlyph: ""
    property string placeholder: "Search apps, files, actions…"
    // M-09 choreography: the ms since open drive the glyph, placeholder and caret phases; `typed`
    // skips the placeholder's rise.
    property bool typed: false
    // TODO(phase): cursorDelegate: a 2 px Rectangle (accent) whose opacity toggles every
    //   caretPeriodMs / 2 from caretStartMs after open; solid for caretPeriodMs after each edit.
    // The caret blinks (false while typing and before 300 ms).
    property bool caretBlinking: false

    // TODO(phase): Keys.onPressed on the TextInput: emit keyPressed(event) first; event.accepted
    //   → stop; Backspace with empty text and a scope → scopeRemoved().
    // Every key press, before the TextInput sees it; a handler sets event.accepted to consume it.
    signal keyPressed(var event)
    // The text changed by typing, pasting or deleting.
    signal edited(string text)
    // Backspace on an empty query with a scope (M-12 reverse).
    signal scopeRemoved()

    implicitHeight: Tokens.surfaces.spotlight.fieldHeight

    // TODO(phase): input.forceActiveFocus().
    // Give the TextInput the keyboard focus (Component.onCompleted of Spotlight, after menus).
    function focusField(): void { throw new Error("not implemented"); }
    // TODO(phase): _silent = true; input.text = value; input.cursorPosition = value.length;
    //   _silent = false (onTextChanged emits edited only when !_silent).
    // Replace the text without emitting edited() (args, rewrites), caret at the end.
    function setText(value: string): void { throw new Error("not implemented"); }
}
