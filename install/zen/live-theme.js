// Zen follows the theme as it changes (the first line of this file is never run: autoconfig skips it).
//
// Zen reads its stylesheets and prefs, and Dark Reader its colours, once, as they start. This is Firefox's autoconfig
// script: it runs inside the browser WITH ALL ITS RIGHTS, so it's installed by install/steps/zen.sh in Zen's own
// folder, owned by root, and stays short. It takes nothing from the home but:
//   - the two stylesheets Zen loads from the profile anyway (chrome/userChrome.css, userContent.css)
//   - from ~/.local/state/theme/current.json: dark or light, three colours (#rrggbb, nothing else) and a name
// It opens no port, runs no command, and loads no code from anywhere else. In Dark Reader it runs the few lines of
// tellDarkReader() below.
//
// config/theme/apps/zen.sh writes user.js last: once that's another file, everything is applied. Then it leaves in
// $XDG_RUNTIME_DIR/theme-live-zen "<pid> <user.js's time, in seconds>", which zen.sh waits for before it would restart
// Zen.

(() => {
    "use strict";

    const { IOUtils, PathUtils, WebExtensionPolicy } = Cu.getGlobalForObject(Services);
    const { setInterval, setTimeout } = ChromeUtils.importESModule("resource://gre/modules/Timer.sys.mjs");
    const COLOUR = /^#[0-9a-f]{6}$/i;
    const DARK_READER = "addon@darkreader.org";

    async function readTheme() {
        const path = PathUtils.join(Services.env.get("HOME"), ".local", "state", "theme", "current.json");
        const { dark, name, colors } = JSON.parse(await IOUtils.readUTF8(path));
        const theme = { dark: dark !== false, name: String(name), base: colors.base, text: colors.text, iris: colors.iris };
        for (const c of [theme.base, theme.text, theme.iris])
            if (typeof c !== "string" || !COLOUR.test(c))
                throw new Error("a colour isn't #rrggbb");
        if (!/^[\p{L}\p{N} _-]{1,40}$/u.test(theme.name))
            theme.name = "Custom";
        return theme;
    }

    // over the ones read as Zen started: as an agent sheet, whose !important wins over theirs. As data, which makes each
    // version another sheet
    const shown = new Map();
    async function swapSheet(path) {
        const service = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
        const uri = Services.io.newURI("data:text/css;charset=utf-8," + encodeURIComponent(await IOUtils.readUTF8(path)));
        const old = shown.get(path);
        if (old?.spec === uri.spec)
            return;
        service.loadAndRegisterSheet(uri, service.AGENT_SHEET);
        if (old)
            service.unregisterSheet(old, service.AGENT_SHEET);
        shown.set(path, uri);
    }

    // the same as zen.sh's user.js
    function setPrefs(theme) {
        Services.prefs.setIntPref("zen.view.window.scheme", theme.dark ? 0 : 1);
        Services.prefs.setIntPref("layout.css.prefers-color-scheme.content-override", theme.dark ? 0 : 1);
        Services.prefs.setStringPref("zen.theme.accent-color", theme.iris);
        Services.prefs.setStringPref("browser.display.background_color.dark", theme.base);
    }

    // Runs inside Dark Reader's background page: a frame with one of its own settings pages sends the message those send
    // when a colour is picked there. Its pages then change at once, where a restart of it has it read each one again
    // (0.8 s on YouTube)
    function tellDarkReader(theme) {
        const frame = content.document.createElement("iframe");
        frame.src = "/ui/stylesheet-editor/index.html";
        frame.onload = () => {
            const win = frame.contentWindow;
            win.wrappedJSObject.chrome.runtime.sendMessage(Cu.cloneInto({ type: "ui-bg-set-theme", data: theme }, win));
            content.setTimeout(() => frame.remove(), 1000);
        };
        content.document.body.append(frame);
    }

    // as darkreader.py does while Zen is closed: only the mode and that mode's colours
    async function setDarkReader(theme) {
        const { AddonManager } = ChromeUtils.importESModule("resource://gre/modules/AddonManager.sys.mjs");
        const { extensionStorageSync } = ChromeUtils.importESModule("resource://gre/modules/ExtensionStorageSync.sys.mjs");
        const addon = await AddonManager.getAddonByID(DARK_READER);
        const extension = WebExtensionPolicy.getByID(DARK_READER)?.extension;
        if (!addon?.isActive || !extension)
            return;
        const now = await extensionStorageSync.get(extension, ["theme", "syncSettings"]);
        if (now.syncSettings === false)
            return;
        const which = theme.dark ? "dark" : "light";
        const wanted = {
            mode: theme.dark ? 1 : 0,
            [which + "SchemeBackgroundColor"]: theme.base,
            [which + "SchemeTextColor"]: theme.text,
            [which + "ColorScheme"]: theme.name,
        };
        if (Object.keys(wanted).every(k => now.theme?.[k] === wanted[k]))
            return;
        const page = [...extension.views].find(v => v.viewType === "background")?.xulBrowser;
        page?.messageManager.loadFrameScript("data:application/javascript;charset=utf-8," + encodeURIComponent(`(${tellDarkReader})(${JSON.stringify(wanted)})`), false);

        // it saves what it was told within a second or so: when it hasn't, it's restarted on the new colours. Not
        // waited for: the rest is done
        setTimeout(async () => {
            try {
                const { theme: saved } = await extensionStorageSync.get(extension, ["theme"]);
                if (Object.keys(wanted).every(k => saved?.[k] === wanted[k]) || darkReaderWanted !== wanted)
                    return;
                await extensionStorageSync.set(extension, { theme: Object.assign({}, saved, wanted) });
                await addon.reload();
            } catch (e) {
                Cu.reportError("live-theme: Dark Reader: " + e);
            }
        }, page ? 3000 : 0);
        darkReaderWanted = wanted;
    }
    let darkReaderWanted = null;

    async function mark(time) {
        const dir = Services.env.get("XDG_RUNTIME_DIR");
        if (dir)
            await IOUtils.writeUTF8(PathUtils.join(dir, "theme-live-zen"), `${Services.appinfo.processID} ${Math.floor(time / 1000)}\n`);
    }

    let applied = 0, busy = false;

    async function check(profile) {
        if (busy)
            return;
        busy = true;
        try {
            const { lastModified } = await IOUtils.stat(PathUtils.join(profile, "user.js"));
            if (lastModified !== applied) {
                // the first time, it's what Zen has just started with
                if (applied !== 0) {
                    const theme = await readTheme();
                    for (const sheet of ["userChrome.css", "userContent.css"])
                        await swapSheet(PathUtils.join(profile, "chrome", sheet));
                    setPrefs(theme);
                    await setDarkReader(theme);
                }
                applied = lastModified;
                await mark(lastModified);
            }
        } catch (e) {
            // tried again at the next check; without the mark, zen.sh restarts Zen
            Cu.reportError("live-theme: " + e);
        }
        busy = false;
    }

    const start = {
        observe() {
            Services.obs.removeObserver(start, "browser-delayed-startup-finished");
            const profile = Services.dirsvc.get("ProfD", Ci.nsIFile).path;
            check(profile);
            // one file's date, five times a second
            setInterval(() => check(profile), 200);
        },
    };
    Services.obs.addObserver(start, "browser-delayed-startup-finished");
})();
