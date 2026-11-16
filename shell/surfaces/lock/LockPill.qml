// The lock's password pill (session.md §1): 320 × 44, sunken, radius 22, placeholder "Password
// for <user>", the dots, a glyph at the end (lock; fingerprint while the reader listens; a check
// once PAM said yes). A wrong password shakes it ±8 px three times over 320 ms and clears the
// field; the field keeps the keyboard.
// Owner: S6.
import QtQuick

Item {
    id: root

    // The user's name for the placeholder.
    property string user: ""
    // PAM is checking: Enter waits, the glyph pulses once.
    property bool busy: false
    // PAM said yes: the glyph turns into a check.
    property bool accepted: false
    // The fingerprint glyph shows (the reader listens).
    property bool fingerprint: false
    // Session.wrongCount: a change shakes the pill and clears the field.
    property int wrongCount: 0
    // The shake's offset in px (animated).
    property real _shake: 0

    // Enter with the typed password.
    signal submitted(string password)

    // Take the keyboard.
    function forceFocus(): void { throw new Error("not implemented"); }
    // Empty the field (after an answer; it keeps the keyboard).
    function clear(): void { throw new Error("not implemented"); }

    // TODO(phase): content: Field (password, placeholder "Password for <user>", sunken, radius
    // pillRadius) with the end glyph (lock / fingerprint / check); the shake on wrongCount
    // (catalogue lock.shake × shakeCount over shakeMs) and clear; Enter → submitted.
}
