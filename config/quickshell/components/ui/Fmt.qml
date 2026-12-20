pragma Singleton
import Quickshell

// small text helpers shared by the panels
Singleton {
    // "1 update", "3 updates"
    function plural(n, one) {
        return n + " " + (n === 1 ? one : one + "s");
    }

    // seconds -> "m:ss"
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
}
