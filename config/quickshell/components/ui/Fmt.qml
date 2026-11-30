pragma Singleton
import Quickshell

// small text helpers shared by the panels
Singleton {
    // "1 update", "3 updates"
    function plural(n, one) {
        return n + " " + (n === 1 ? one : one + "s");
    }
}
