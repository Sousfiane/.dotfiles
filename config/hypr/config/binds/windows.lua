-- Windows: closing, fullscreen, floating, focus, moving them along the strip and in their stack, the mouse.

--------------------------------------------------
-- 🪟 Window management
--------------------------------------------------

hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Close active window" })

hl.bind("SUPER + F", hl.dsp.window.fullscreen(), { description = "Toggle fullscreen" })

hl.bind("SUPER + SHIFT + F", require("actions.floating").toggle, { description = "Toggle floating and resize window" })

hl.bind("SUPER + P", require("actions.popout").toggle, { description = "Toggle picture-in-picture / popup mode" })

--------------------------------------------------
-- 🧭 Focus (vim-style)
--------------------------------------------------

hl.bind("SUPER + H", hl.dsp.layout("focus l"), { description = "Focus window left" })
hl.bind("SUPER + J", hl.dsp.layout("focus d"), { description = "Focus window down" })
hl.bind("SUPER + K", hl.dsp.layout("focus u"), { description = "Focus window up" })
hl.bind("SUPER + L", hl.dsp.layout("focus r"), { description = "Focus window right" })

--------------------------------------------------
-- 🔄 Swap windows
--------------------------------------------------

hl.bind("SUPER + SHIFT + H", hl.dsp.layout("swapcol l"), { description = "Swap column left" })
hl.bind("SUPER + SHIFT + L", hl.dsp.layout("swapcol r"), { description = "Swap column right" })

--------------------------------------------------
-- 📚 Stacks (several windows in one column)
--------------------------------------------------

local stack = require("actions.stack")

hl.bind("SUPER + SHIFT + J", stack.left, { description = "Stack with the column on the left, or leave it" })
hl.bind("SUPER + SHIFT + K", stack.right, { description = "Stack with the column on the right, or leave it" })
hl.bind("SUPER + CTRL + J", hl.dsp.window.move({ direction = "down" }), { description = "Move window down its stack" })
hl.bind("SUPER + CTRL + K", hl.dsp.window.move({ direction = "up" }), { description = "Move window up its stack" })

--------------------------------------------------
-- 🖱️ The strip (scrolling layout), as on a trackpad
--------------------------------------------------

-- the wheel goes along the strip, column by column (down is right); with SHIFT, workspace by workspace
hl.bind("SUPER + mouse_down", hl.dsp.layout("focus r"), { description = "Focus column right (wheel)" })
hl.bind("SUPER + mouse_up", hl.dsp.layout("focus l"), { description = "Focus column left (wheel)" })
hl.bind("SUPER + SHIFT + mouse_down", hl.dsp.focus({ workspace = "m+1" }), { description = "Next workspace (wheel)" })
hl.bind("SUPER + SHIFT + mouse_up", hl.dsp.focus({ workspace = "m-1" }), { description = "Previous workspace (wheel)" })

-- the column's width, through the layout's widths (⅓, ½, ⅔, full: scrolling:explicit_column_widths), as
-- macOS tiles a window to halves and thirds
-- (CTRL: SUPER + ALT + a letter is OBS's)
hl.bind("SUPER + R", hl.dsp.layout("colresize +conf"), { description = "Column wider (⅓ ½ ⅔ full)" })
hl.bind("SUPER + CTRL + R", hl.dsp.layout("colresize -conf"), { description = "Column narrower" })
hl.bind("SUPER + CTRL + mouse_up", hl.dsp.layout("colresize +conf"), { description = "Column wider (wheel)" })
hl.bind("SUPER + CTRL + mouse_down", hl.dsp.layout("colresize -conf"), { description = "Column narrower (wheel)" })

--------------------------------------------------
-- 🖱️ Mouse actions
--------------------------------------------------

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Drag window" })
