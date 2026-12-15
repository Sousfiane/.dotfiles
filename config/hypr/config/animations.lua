-- The motion of theme.json (config/theme), which quickshell/config/Motion.qml reads too: the same curves and durations
-- for windows as for the shell's panels.
--   move   (easeInOutQuart) A -> B, both on screen
--   enter  (easeOutExpo)    arriving
--   exit   (easeInQuart)    leaving
--   spring (easeOutBack, soft; Hyprland's only) a window arriving or moving along the strip: past the mark by a few
--          percent and back, as macOS's windows settle
local motion = require("lib.theme").motion

for name, p in pairs(motion.curves) do
	hl.curve(name, { type = "bezier", points = { { p[1], p[2] }, { p[3], p[4] } } })
end

-- a duration of theme.json (ms) as Hyprland's speed, in tenths of a second
local function speed(duration)
	return motion.durations[duration] / 100
end

-- windows: the strip glides and settles (columns resizing, swapping, scrolling into view), a new one grows
-- in from 90 % of its size
hl.animation({ leaf = "windows", enabled = true, speed = speed("spring"), bezier = "spring", style = "slide" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = speed("spring"), bezier = "spring", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = speed("out"), bezier = "exit", style = "slide" })
hl.animation({ leaf = "layersIn", enabled = true, speed = speed("normal"), bezier = "enter", style = "popin" })
hl.animation({ leaf = "layersOut", enabled = true, speed = speed("out"), bezier = "exit", style = "popin" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = speed("normal"), bezier = "enter" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = speed("out"), bezier = "exit" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = speed("fast"), bezier = "enter" })
hl.animation({ leaf = "border", enabled = false })
hl.animation({ leaf = "workspaces", enabled = true, speed = speed("normal"), bezier = "move", style = "slidefade 10%" })
