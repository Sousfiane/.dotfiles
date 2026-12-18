-- The keyboard's volume, brightness and media keys, through Quickshell (which shows the OSD).
local shell = require("lib.shell")

--------------------------------------------------
-- 🔊 Volume (Quickshell shows the OSD)
--------------------------------------------------

hl.bind("XF86AudioRaiseVolume", shell("audio", "up"), { locked = true, repeating = true, description = "Raise volume" })
hl.bind(
	"XF86AudioLowerVolume",
	shell("audio", "down"),
	{ locked = true, repeating = true, description = "Lower volume" }
)
hl.bind("XF86AudioMute", shell("audio", "mute"), { locked = true, description = "Toggle audio mute" })
hl.bind("XF86AudioMicMute", shell("audio", "micMute"), { locked = true, description = "Toggle microphone mute" })

--------------------------------------------------
-- 🔆 Brightness (Quickshell shows the OSD)
--------------------------------------------------

hl.bind(
	"XF86MonBrightnessUp",
	shell("brightness", "up"),
	{ locked = true, repeating = true, description = "Raise brightness" }
)
hl.bind(
	"XF86MonBrightnessDown",
	shell("brightness", "down"),
	{ locked = true, repeating = true, description = "Lower brightness" }
)

--------------------------------------------------
-- 🎵 Media keys
--------------------------------------------------

hl.bind("XF86AudioNext", shell("media", "next"), { locked = true, description = "Next media track" })
hl.bind("XF86AudioPrev", shell("media", "previous"), { locked = true, description = "Previous media track" })
hl.bind("XF86AudioPlay", shell("media", "toggle"), { locked = true, description = "Play/Pause media" })
hl.bind("XF86AudioPause", shell("media", "toggle"), { locked = true, description = "Play/Pause media" })
