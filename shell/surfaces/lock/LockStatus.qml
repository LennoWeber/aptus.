// The lock's bottom row (session.md §1): the notification count on the left (counts only, never
// titles: lock.showNotificationCount), the playing track with ◁ ⏸ ▷ in the middle (lock.showMedia;
// the controls work without unlocking), battery and network on the right.
// Owner: S6.
import QtQuick

Item {
    id: root

    // The monitor this row is on (only the primary monitor shows it).
    property string monitorName: ""

    // TODO(phase): content: "3 notifications" (Notifications.unread, lock.showNotificationCount),
    // the active player's track with previous / play-pause / next (Media, lock.showMedia),
    // battery (Power) and network (Network) glyphs with the percentage.
}
