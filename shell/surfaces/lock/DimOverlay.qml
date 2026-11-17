// The idle dim on an external monitor (session.md §2): an input-less overlay window with the
// shadow role at idleExternalDimAlpha, faded in over idleDimMs and out over idleRestoreMs. eDP-1
// dims its backlight instead (Idle).
// Owner: S6.
import QtQuick
import Quickshell

PanelWindow {
    id: root

    // The screen this overlay covers (Variants' model data).
    required property ShellScreen modelData
    // Idle.dimmed.
    property bool shown: false

    // TODO(phase): an Overlay layer window (aptus-dim) without input or keyboard; the shadow role
    // at idleExternalDimAlpha, opacity following `shown`.
}
