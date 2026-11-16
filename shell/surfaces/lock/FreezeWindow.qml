// One monitor's capture before the lock (M-25 at 0): an input-less overlay window holding a
// ScreencopyView of the output (live: false). Once the frame is in, it grabs it to an in-memory
// image and reports it; Lock keeps the image for the lock surface's crossfade. It shows the same
// pixels as the desktop under it, so it is invisible while it exists.
// Owner: S6.
import QtQuick
import Quickshell

PanelWindow {
    id: root

    // The screen this window captures (Variants' model data).
    required property ShellScreen modelData
    // The grab was asked for (once).
    property bool _grabbing: false

    // The frame is grabbed: the ItemGrabResult (its url shows it in memory).
    signal grabbed(string monitor, var result)

    // The ScreencopyView has its frame: grab it once.
    function _grab(): void { throw new Error("not implemented"); }

    // TODO(phase): window: screen modelData, Overlay layer, namespace aptus-freeze, exclusion
    // ignore, no keyboard, an empty input mask, transparent; content: a ScreencopyView of the
    // screen (live: false) filling it; hasContent → _grab.
}
