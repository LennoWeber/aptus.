// Keep awake (deck.md §4, session.md §2): a hidden 1 px input-less shell surface holding a Wayland
// IdleInhibitor while Idle.keepAwake is on; Idle's own monitors respect it like any app's.
// Owner: S6.
import QtQuick
import Quickshell

PanelWindow {
    id: root
}
