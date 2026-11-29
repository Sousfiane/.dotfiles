// Spotify follows the theme as it changes: `spicetify refresh` (config/theme/apps/spotify.sh) writes colors.css again
// in Spotify's own folder, and this reads it every other second and puts a changed one over the one it started with.
(function liveTheme() {
    const link = document.querySelector('link.userCSS[href*="colors.css"]');
    if (!link)
        return;
    const style = document.createElement("style");
    let last = null;

    async function check() {
        try {
            const answer = await fetch(link.href, { cache: "no-store" });
            const css = await answer.text();
            if (!answer.ok || !/--spice-main:[\s\S]*}\s*$/.test(css) || css === last)
                return;
            // the first is the one already shown
            if (last !== null) {
                style.textContent = css;
                document.body.append(style);
            }
            last = css;
        } catch (e) {
            // half written, or gone for a moment: the next time
        }
    }

    check();
    setInterval(check, 2000);
})();
