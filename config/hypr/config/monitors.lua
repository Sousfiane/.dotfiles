-- The screens, matched by their name (make, model, serial: `hyprctl monitors all`), not by the port they're
-- on: a cable moved to another port keeps its settings. The greeter uses this file too (greeter.lua).

-- any screen not named here (another machine's, a new one): its preferred mode, placed and scaled by
-- Hyprland, as in Hyprland's own default config
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

local ASUS = "desc:ASUSTek COMPUTER INC VG259QR M5LMQS094202"
local IIYAMA = "desc:iiyama Corporation PL2488H 0"

-- the screens named here, left to right, with what the displays panel changed on top (actions/displays.lua)
local displays = require("actions.displays")
local tv = require("actions.tv")

-- Its preferred mode, 4K at 60 Hz: at 120 Hz its picture goes black at times (the HDMI 2.1 link, likely its cable).
-- 120 Hz, when it's offered, can be tried from the panel; the list is the one read as the TV connected, never read
-- again while it stays connected (aquamarine issue 412): plugging it in again gets a missing mode. At scale 2 it takes
-- the room of a 1080p screen, kept for it while it's off.
displays.define({
	output = tv.output,
	mode = "preferred",
	scale = 2,
	room = 1920,
	off = function()
		return not tv.on()
	end,
	toggle = tv.toggle,
})
displays.define({
	output = ASUS,
	mode = "1920x1080@165",
	scale = 1,
	main = true,
})
displays.define({ output = IIYAMA, mode = "1920x1080@60", scale = 1 })

displays.load()

-- The themed workspaces (rules.lua) each on their screen, games on the 165 Hz one; the others open on the focused
-- screen. While a screen is off, its workspaces are on another.
for id, output in pairs({ ASUS, ASUS, IIYAMA, ASUS, IIYAMA, ASUS }) do
	hl.workspace_rule({ workspace = tostring(id), monitor = output, default = id == 1 or id == 3 })
end
