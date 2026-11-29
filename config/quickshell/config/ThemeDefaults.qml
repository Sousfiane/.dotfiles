pragma Singleton
import Quickshell
import QtQuick

// What the theme falls back on where the merged one (~/.local/state/theme/current.json) is missing or says
// nothing: Rosé Pine Moon. For the shell (Theme) and the login screen (GreeterTheme): it reads no file, so it's the
// same whoever runs it.
Singleton {
    readonly property var parts: ({
            colors: {
                base: "#232136",
                surface: "#2a273f",
                overlay: "#393552",
                muted: "#6e6a86",
                subtle: "#908caa",
                text: "#e0def4",
                love: "#eb6f92",
                gold: "#f6c177",
                rose: "#ea9a97",
                pine: "#3e8fb0",
                foam: "#9ccfd8",
                iris: "#c4a7e7",
                highlightLow: "#2a283e",
                highlightMed: "#44415a",
                highlightHigh: "#56526e"
            },
            font: {
                ui: "JetBrainsMono Nerd Font",
                uiPixelSize: 13,
                mono: "JetBrainsMonoNL Nerd Font",
                monoPointSize: 10,
                app: "Noto Sans",
                appPointSize: 10
            },
            radius: {
                small: 3,
                medium: 6,
                large: 6
            },
            opacity: {
                panel: 0.95,
                control: 0.75,
                terminal: 0.8
            },
            titleBar: {
                height: 28,
                textSize: 12,
                textWeight: 600,
                padding: 8,
                dotSize: 12,
                dotGap: 8,
                inactiveDotAlpha: 0.5,
                buttons: [
                    { color: "love", action: "close" },
                    { color: "gold", action: "fullscreen" },
                    { color: "foam", action: "float" },
                    { color: "iris", action: "popout" }
                ]
            }
        })

    // `theme` (the parsed file, or null) with what it lacks filled in
    function fill(theme) {
        const out = Object.assign({}, theme);
        for (const part in parts)
            out[part] = Object.assign({}, parts[part], out[part]);
        return out;
    }
}
