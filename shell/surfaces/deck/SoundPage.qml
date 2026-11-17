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

    // The page (pages.js sound): outputs, inputs, apps.
    readonly property var model: ({ outputs: [], inputs: [], apps: [] })
    // Scroll to Inputs when opened from the microphone slider ({ section: "input" }).
    property string startAt: ""
}
