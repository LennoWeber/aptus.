// A QR code drawn from js/qr.js (the Wi-Fi share of surfaces/deck.md §8): scanners need dark on
// light, so in both modes it uses the light mode's palette (Tokens.raw.palettes[raw.modes.light]:
// ink.main modules on its ground), not the current mode's; deck.qrModule px per module, deck.qrQuiet
// modules of margin. A payload too long for version 10-M draws nothing (WifiPage says so).
// Owner: S5.
import QtQuick
import qs.core
import "js/qr.js" as Q

Item {
    id: root

    // The text to encode ("" draws nothing).
    property string text: ""
    // The encoded matrix (qr.js), or null (empty or too long).
    readonly property var matrix: _encode(text)

    readonly property var _light: Tokens.raw.palettes ? Tokens.raw.palettes[Tokens.raw.modes.light] : null
    readonly property int _module: Tokens.surfaces.deck.qrModule
    readonly property int _quiet: Tokens.surfaces.deck.qrQuiet
    function _encode(t: string): var {
        if (t === "") return null;
        try { return Q.encode(t); } catch (e) { Log.warn("surface.deck", "QR: " + e.message); return null; }
    }

    implicitWidth: matrix ? (matrix.size + 2 * _quiet) * _module : 0
    implicitHeight: implicitWidth
    onMatrixChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        visible: root.matrix !== null && root._light !== null
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const m = root.matrix;
            if (!m || !root._light) return;
            const u = root._module, q = root._quiet;
            ctx.fillStyle = root._light.ground;
            ctx.fillRect(0, 0, width, height);
            ctx.fillStyle = root._light.ink.main;
            for (let y = 0; y < m.size; y++)
                for (let x = 0; x < m.size; x++)
                    if (m.modules[y * m.size + x]) ctx.fillRect((x + q) * u, (y + q) * u, u, u);
        }
    }
}
