// Spotify follows the theme as it changes: `spicetify refresh` (config/theme/apps/spotify.py) writes colors.css again
// in Spotify's own folder, and this reads it every other second, over the one it started with.
(function liveTheme() {
    const link = document.querySelector('link.userCSS[href*="colors.css"]');
    if (!link)
        return;
    // right after it, not at the end: user.css stays later, so the theme's own overrides of the colors still win
    const style = document.createElement("style");
    link.after(style);

    async function follow() {
        try {
            const css = await (await fetch(link.href, { cache: "no-store" })).text();
            // whole, not half written
            if (css !== style.textContent && /--spice-main:[\s\S]*}\s*$/.test(css))
                style.textContent = css;
        } catch (e) {
            // gone for a moment: the next time
        }
        setTimeout(follow, 2000);
    }
    follow();
})();
