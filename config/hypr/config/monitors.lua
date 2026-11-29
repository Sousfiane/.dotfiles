-- The screens, matched by their name (make, model, serial: `hyprctl monitors all`), not by the port they're
-- on: a cable moved to another port keeps its settings. The greeter uses this file too (greeter.lua).

local ASUS = "desc:ASUSTek COMPUTER INC VG259QR M5LMQS094202"
local IIYAMA = "desc:iiyama Corporation PL2488H 0"

-- any screen not named here (another machine's, a new one): its preferred mode, placed and scaled by
-- Hyprland, as in Hyprland's own default config
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

hl.monitor({ output = ASUS, mode = "1920x1080@165", position = "1920x0", scale = 1 })
hl.monitor({ output = IIYAMA, mode = "1920x1080@60", position = "3840x0", scale = 1 })

-- the TV, on or off, left of the ASUS: its room (0 to 1920) is kept either way
require("actions.tv").apply()
