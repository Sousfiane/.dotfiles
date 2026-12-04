-- Windows: closing, fullscreen, floating, focus, the main window and the stack, the mouse.

--------------------------------------------------
-- 🪟 Window management
--------------------------------------------------

hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Close active window" })

hl.bind("SUPER + F", hl.dsp.window.fullscreen(), { description = "Toggle fullscreen" })

hl.bind("SUPER + SHIFT + F", require("actions.floating").toggle, { description = "Toggle floating and resize window" })

-- a window floats once dragged by its title bar and let go mid-screen, and tiles let go on an edge
-- (actions/snap.lua); this floats the whole workspace, or tiles it whole when everything floats (actions/wsmode.lua),
-- as the bar's glyph does
hl.bind("SUPER + T", function()
	require("actions.wsmode").toggle()
end, { description = "Float the whole workspace, or tile it whole" })

hl.bind("SUPER + P", require("actions.popout").toggle, { description = "Toggle picture-in-picture / popup mode" })

--------------------------------------------------
-- 🧭 Focus (vim-style)
--------------------------------------------------

-- to the window on that side, on the next screen past the edge
hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }), { description = "Focus window left" })
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }), { description = "Focus window down" })
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }), { description = "Focus window up" })
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }), { description = "Focus window right" })

--------------------------------------------------
-- 🔄 Main window and stack (the master layout, config/layout.lua)
--------------------------------------------------

-- the window swapped with the one on that side: from the top of the stack, left makes it the main window
hl.bind("SUPER + SHIFT + H", hl.dsp.window.swap({ direction = "left" }), { description = "Swap window left" })
hl.bind("SUPER + SHIFT + J", hl.dsp.window.swap({ direction = "down" }), { description = "Swap window down" })
hl.bind("SUPER + SHIFT + K", hl.dsp.window.swap({ direction = "up" }), { description = "Swap window up" })
hl.bind("SUPER + SHIFT + L", hl.dsp.window.swap({ direction = "right" }), { description = "Swap window right" })
-- on the main window itself: swapped with the top of the stack
hl.bind("SUPER + SHIFT + M", hl.dsp.layout("swapwithmaster"), { description = "Make it the main window" })

-- the main window's width, a sixth of the screen at a time: from ½, ⅔ and ⅓ one step away (dragging the border
-- between them sets any). (CTRL: SUPER + ALT + a letter is OBS's)
local WIDER, NARROWER = hl.dsp.layout("mfact +0.1667"), hl.dsp.layout("mfact -0.1667")
hl.bind("SUPER + R", WIDER, { description = "Main window wider (by ⅙)" })
hl.bind("SUPER + CTRL + R", NARROWER, { description = "Main window narrower (by ⅙)" })
hl.bind("SUPER + CTRL + mouse_up", WIDER, { description = "Main window wider (wheel)" })
hl.bind("SUPER + CTRL + mouse_down", NARROWER, { description = "Main window narrower (wheel)" })

-- the wheel goes through the windows, the main one then down the stack (down is next); with SHIFT, through the
-- workspaces
hl.bind("SUPER + mouse_down", hl.dsp.layout("cyclenext"), { description = "Next window (wheel)" })
hl.bind("SUPER + mouse_up", hl.dsp.layout("cycleprev"), { description = "Previous window (wheel)" })
hl.bind("SUPER + SHIFT + mouse_down", hl.dsp.focus({ workspace = "m+1" }), { description = "Next workspace (wheel)" })
hl.bind("SUPER + SHIFT + mouse_up", hl.dsp.focus({ workspace = "m-1" }), { description = "Previous workspace (wheel)" })

--------------------------------------------------
-- 🖱️ Mouse actions
--------------------------------------------------

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Drag window" })
