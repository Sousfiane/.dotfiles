-- Workspaces: going to one, sending a window to one, moving one to another monitor.

--------------------------------------------------
-- 📑 Workspaces
--------------------------------------------------

-- by keycode (1 is 10, 0 is 19 for workspace 10): the number row, whatever it types
for i = 1, 10 do
	local code = 9 + i
	hl.bind("SUPER + code:" .. code, hl.dsp.focus({ workspace = i }), { description = "Switch to workspace " .. i })
	hl.bind(
		"SUPER + SHIFT + code:" .. code,
		hl.dsp.window.move({ workspace = i }),
		{ description = "Move window to workspace " .. i }
	)
end

hl.bind("SUPER + Tab", hl.dsp.focus({ workspace = "m+1" }), { description = "Next workspace" })

hl.bind("SUPER + SHIFT + Tab", hl.dsp.focus({ workspace = "m-1" }), { description = "Previous workspace" })

hl.bind("SUPER + CTRL + Tab", hl.dsp.focus({ workspace = "previous" }), { description = "Toggle previous workspace" })

hl.bind("SUPER + SHIFT + N", hl.dsp.focus({ workspace = "emptym" }), { description = "Go to first empty workspace" })

-- on the touchpad, three fingers sideways: the workspace follows them, left to the next one (a new one after the last)
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

--------------------------------------------------
-- 🔀 Move workspace between monitors
--------------------------------------------------

hl.bind(
	"SUPER + CTRL + H",
	hl.dsp.workspace.move({ monitor = "l" }),
	{ description = "Move workspace to left monitor" }
)

hl.bind(
	"SUPER + CTRL + L",
	hl.dsp.workspace.move({ monitor = "r" }),
	{ description = "Move workspace to right monitor" }
)
