pragma Singleton
import Quickshell
import QtQuick
import qs.config
import qs.services.util

// Finding the desktop entry an app goes by (its icon and readable name, and how to launch it) from what
// the dock, the workspace cards, the tray and the notifications know of it: a window class, a tray id,
// a notification's app name, a window title. Cached: heuristicLookup walks every entry.
Singleton {
    readonly property var all: DesktopEntries.applications.values

    // emptied when entries change (an app installed or removed): they are new objects then
    LookupCache {
        id: cache
    }
    onAllChanged: cache.clear()
    onNamedChanged: cache.clear()

    // the entries by name, as titles are compared, the longest first: worked out once, a window can change its title
    // many times a second
    readonly property var named: all.filter(a => !a.noDisplay).map(a => ({
                entry: a,
                key: Games.normalize(a.name)
            })).filter(n => n.key !== "").sort((a, b) => b.entry.name.length - a.entry.name.length)

    // the entry whose id or StartupWMClass is `name` (any case), else Quickshell's best guess, else null
    function entryFor(name) {
        if (!name)
            return null;
        const key = name.toLowerCase();
        if (cache.has(key))
            return cache.get(key);
        const exact = all.find(a => a.id.toLowerCase() === key || (a.startupClass ?? "").toLowerCase() === key);
        return cache.put(key, exact ?? DesktopEntries.heuristicLookup(name) ?? null);
    }

    // the entry whose name starts a window's title, ending at a word boundary: a game from Heroic runs with a shared class
    // (steam_app_default) that no entry claims, but its title begins with the game's name, the name of
    // the shortcut Heroic writes for it. The longest name wins
    function entryForTitle(title) {
        if (!title)
            return null;
        const key = "title:" + title;
        if (cache.has(key))
            return cache.get(key);
        const t = Games.normalize(title);
        const found = named.find(n => t === n.key || t.startsWith(n.key + " "));
        return cache.put(key, found?.entry ?? null);
    }

    // the entry of a Hyprland window: by its class, else by its title
    function entryForWindow(w) {
        const cls = Windows.appClass(w);
        if (cls === "")
            return null;
        return entryFor(cls) ?? entryForTitle(w.title ?? "");
    }

    // an Image source for a Hyprland window's icon: its entry's, else its game's cover, else one named after its class
    function iconFor(w) {
        const entry = entryForWindow(w);
        const cls = Windows.appClass(w);
        const game = entry ? null : Games.gameFor(cls, w.title ?? "");
        return Images.icon(entry?.icon ?? game?.art ?? cls.toLowerCase(), "application-x-executable");
    }

    // starts a desktop entry, or one of its actions. Through uwsm-app, as everything here that may start an app: in
    // the shell's own unit, it would close when that restarts
    function run(entry, action) {
        const command = action ? action.command : entry.command;
        const cmd = entry.runInTerminal ? Config.floatingTerm(command) : command;

        Quickshell.execDetached({
            command: ["uwsm-app", "--", ...cmd],
            workingDirectory: entry.workingDirectory
        });
    }
}
