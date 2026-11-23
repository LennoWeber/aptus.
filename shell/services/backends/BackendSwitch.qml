pragma ComponentBehavior: Bound
// The backend or its double for a hardware service (Audio, Bt, Network, Power), chosen once.
// Isolation invariant (phase 6, review: an allowlist): a test shell never loads a real backend.
// Under APTUS_TEST only the double loads (the real backend's LazyLoader is never active); a write
// the service asks `refused()` about goes through only to the double, and the real backend
// appearing in a test is logged on its own.
// Owner: S3 (shared by the S5 services).
import QtQuick
import Quickshell
import qs.core

Scope {
    id: root

    // The service's log category ("service.audio") and the backend's name in its lines ("PipeWire").
    required property string category
    required property string backendName
    // The real backend and the test double (both with the backend file's interface).
    required property Component backend
    required property Component testDouble
    // Under APTUS_TEST: the double instead of the real backend.
    readonly property bool usesDouble: Paths.test
    // The loaded backend or double (null while none is).
    readonly property var item: usesDouble ? doubleLoader.item : backendLoader.item

    // A write is refused (and logged) under APTUS_TEST unless it goes to the double with the real
    // backend absent; outside a test nothing is refused.
    function refused(what: string): bool {
        if (!Paths.test) return false;
        if (item && item.isDouble === true && !backendLoader.item) return false;
        Log.error(category, what + " refused in a test (no double, or the " + backendName + " backend loaded)");
        return true;
    }

    LazyLoader {
        id: backendLoader
        active: !root.usesDouble
        component: root.backend
    }
    LazyLoader {
        id: doubleLoader
        active: root.usesDouble
        component: root.testDouble
    }
    Connections {
        target: backendLoader
        function onItemChanged(): void {
            if (Paths.test && backendLoader.item) Log.error(root.category, root.backendName + " backend loaded in a test");
        }
    }
}
