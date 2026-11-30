pragma Singleton
import Quickshell
import QtQuick

// Colour helpers. Reads no file, so the login screen can use it too.
Singleton {
    // `c` with opacity `a` (0..1). A palette's colours are hex strings: made a colour first (a string has no r, g, b:
    // black)
    function alpha(c, a) {
        const k = Qt.tint(c, "transparent");
        return Qt.rgba(k.r, k.g, k.b, a);
    }
}
