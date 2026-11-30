// Zen follows the theme as it changes (the first line of this file is never run: autoconfig skips it).
//
// Zen reads its stylesheets and prefs, and Dark Reader its colours, once, as they start. This is Firefox's autoconfig
// script: it runs inside the browser WITH ALL ITS RIGHTS, so it's installed by install/steps/zen.sh in Zen's own
// folder, owned by root, and stays short. It takes nothing from the home but:
//   - the two stylesheets Zen loads from the profile anyway (chrome/userChrome.css, userContent.css)
//   - from ~/.local/state/theme/current.json: dark or light, three colours (#rrggbb, nothing else) and a name
// It opens no port, runs no command, and loads no code from anywhere else. In Dark Reader it runs tellDarkReader().
//
// config/theme/apps/zen.sh writes user.js last: once that's another file, everything is applied. Then it leaves in
// $XDG_RUNTIME_DIR/theme-live-zen "<pid> <user.js's time, in seconds>", which tells zen.sh it's done.

(() => {
    "use strict";

    const { IOUtils, PathUtils, WebExtensionPolicy } = Cu.getGlobalForObject(Services);
    const { setTimeout, clearTimeout } = ChromeUtils.importESModule("resource://gre/modules/Timer.sys.mjs");
    const profile = (...path) => PathUtils.join(Services.dirsvc.get("ProfD", Ci.nsIFile).path, ...path);
    const env = (name, ...path) => PathUtils.join(Services.env.get(name), ...path);

    async function readTheme() {
        const { dark, name, darkreader, colors: { base, text, iris } } = await IOUtils.readJSON(env("HOME", ".local", "state", "theme", "current.json"));
        if (![base, text, iris].every(c => /^#[0-9a-f]{6}$/i.test(c)))
            throw new Error("a colour isn't #rrggbb");
        return { dark: dark !== false, name: String(darkreader ?? name), base, text, iris };
    }

    // over the ones read as Zen started: an agent sheet, whose !important wins over theirs. As data: each version is
    // another sheet
    const sheets = Cc["@mozilla.org/content/style-sheet-service;1"].getService(Ci.nsIStyleSheetService);
    let sheet = null;
    async function setSheet() {
        const css = await Promise.all(["userChrome.css", "userContent.css"].map(f => IOUtils.readUTF8(profile("chrome", f))));
        const next = Services.io.newURI("data:text/css;charset=utf-8," + encodeURIComponent(css.join("\n")));
        if (sheet?.spec === next.spec)
            return;
        sheets.loadAndRegisterSheet(next, sheets.AGENT_SHEET);
        if (sheet)
            sheets.unregisterSheet(sheet, sheets.AGENT_SHEET);
        sheet = next;
    }

    // the same as zen.sh's user.js
    function setPrefs({ dark, base, iris }) {
        const { prefs } = Services;
        prefs.setIntPref("zen.view.window.scheme", dark ? 0 : 1);
        prefs.setIntPref("layout.css.prefers-color-scheme.content-override", dark ? 0 : 1);
        prefs.setStringPref("zen.theme.accent-color", iris);
        prefs.setStringPref("browser.display.background_color.dark", base);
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
    let restart = 0;
    async function setDarkReader({ dark, name, base, text }) {
        clearTimeout(restart);
        const { AddonManager } = ChromeUtils.importESModule("resource://gre/modules/AddonManager.sys.mjs");
        const { extensionStorageSync: storage } = ChromeUtils.importESModule("resource://gre/modules/ExtensionStorageSync.sys.mjs");
        const addon = await AddonManager.getAddonByID("addon@darkreader.org");
        const extension = addon?.isActive && WebExtensionPolicy.getByID(addon.id)?.extension;
        if (!extension)
            return;
        const which = dark ? "dark" : "light";
        const wanted = {
            mode: dark ? 1 : 0,
            [which + "SchemeBackgroundColor"]: base,
            [which + "SchemeTextColor"]: text,
            [which + "ColorScheme"]: name,
        };
        const saved = () => storage.get(extension, ["theme", "syncSettings"]);
        const done = ({ theme, syncSettings }) => syncSettings === false || Object.keys(wanted).every(k => theme?.[k] === wanted[k]);
        if (done(await saved()))
            return;

        const page = [...extension.views].find(v => v.viewType === "background")?.xulBrowser;
        page?.messageManager.loadFrameScript("data:application/javascript;charset=utf-8," + encodeURIComponent(`(${tellDarkReader})(${JSON.stringify(wanted)})`), false);

        // it saves what it was told within a second or so: when it hasn't, it's restarted on the new colours
        restart = setTimeout(async () => {
            const now = await saved();
            if (done(now))
                return;
            await storage.set(extension, { theme: { ...now.theme, ...wanted } });
            await addon.reload();
        }, 3000);
    }

    // one file's date, five times a second. The first time, it's what Zen has just started with. One that fails is tried
    // five times, then left until the next change
    let applied = 0, failed = 0, tries = 0;
    async function follow() {
        const { lastModified } = await IOUtils.stat(profile("user.js")).catch(() => ({ lastModified: 0 }));
        try {
            if (lastModified && lastModified !== applied && lastModified !== failed) {
                if (applied) {
                    const theme = await readTheme();
                    await setSheet();
                    setPrefs(theme);
                    await setDarkReader(theme);
                }
                applied = lastModified;
                tries = 0;
                await IOUtils.writeUTF8(env("XDG_RUNTIME_DIR", "theme-live-zen"), `${Services.appinfo.processID} ${Math.floor(applied / 1000)}\n`);
            }
        } catch (e) {
            // without the mark, zen.sh says Zen takes it the next time it opens
            Cu.reportError("live-theme: " + e);
            if (++tries >= 5) {
                failed = lastModified;
                tries = 0;
            }
        }
        setTimeout(follow, 200);
    }

    Services.obs.addObserver(function start(_, topic) {
        Services.obs.removeObserver(start, topic);
        follow();
    }, "browser-delayed-startup-finished");
})();
