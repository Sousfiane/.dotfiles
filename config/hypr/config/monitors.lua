-- The screens, matched by their name (make, model, serial: `hyprctl monitors all`), not by the port they're
-- on: a cable moved to another port keeps its settings. The greeter uses this file too (greeter.lua).
--
-- The TV is off unless turned on: SUPER + T (bindings.lua) or the hub's TV toggle, both toggle_tv() below.
-- The sound goes with it (tv-audio, in local/bin).
-- On, it's left of the ASUS, in the room kept for it. Whether it's on is kept in
-- ~/.local/state/hypr/tv ("on" or "off"), so a reload (a theme change runs one) leaves it as it was; the
-- hub's toggle reads the same file. The greeter's home has none: at the login screen the TV is off.

local M = {}

local TV = "desc:Technical Concepts Ltd Beyond TV 0x00010000"
local ASUS = "desc:ASUSTek COMPUTER INC VG259QR M5LMQS094202"
local IIYAMA = "desc:iiyama Corporation PL2488H 0"

local STATE = os.getenv("HOME") .. "/.local/state/hypr/tv"

local function tv_wanted()
	local file = io.open(STATE, "r")
	if file == nil then
		return false
	end
	local value = file:read("*l")
	file:close()
	return value == "on"
end

local function save(on)
	local file = io.open(STATE, "w")
	if file == nil then
		os.execute("mkdir -p '" .. STATE:match("(.*)/") .. "'")
		file = io.open(STATE, "w")
	end
	if file ~= nil then
		file:write(on and "on\n" or "off\n")
		file:close()
	end
end

-- The TV's 4K mode at 120 Hz (119.88 counts), if Hyprland has it in its list, else nil. A mode not in there
-- would be forced, and the TV stay black. The list is the one read as the TV connected, never read again while
-- it stays connected (aquamarine issue 412): the NVIDIA driver leaves 120 Hz out of it when the TV's HDMI 2.1
-- link isn't up yet (its standby, likely), and once the driver offers it, Hyprland still doesn't see it until
-- the TV is plugged in again. Nothing is found either while the config loads at login, before any screen is there.
local function tv_120()
	for _, m in ipairs(hl.get_monitors({ all = true })) do
		if "desc:" .. m.description == TV then
			for _, mode in ipairs(m.available_modes) do
				local rate = mode.refresh_rate
				if mode.width == 3840 and mode.height == 2160 and rate > 119 and rate < 120.5 then
					return ("3840x2160@%.2f"):format(rate)
				end
			end
		end
	end
	return nil
end

-- The TV's rule, on or off. Only the TV's: the other screens keep their place either way (the TV's room on
-- the left is left empty while it's off), since a screen whose rule changes is set up again, and blinks.
-- The TV at scale 2 takes the room of a 1080p screen.
local function apply_tv(tv)
	if tv then
		-- disabled = false said outright: a rule leaves out what it doesn't set, and the TV's off rule set it.
		-- Its preferred mode is 4K at 60 Hz: 120 Hz is asked for, when it's there.
		hl.monitor({ output = TV, mode = tv_120() or "preferred", position = "0x0", scale = 2, disabled = false })
	else
		-- without this, Hyprland would turn it on like any other screen plugged in
		hl.monitor({ output = TV, disabled = true })
	end
end

-- the sound follows it: to the TV once its audio is up, back to what it was when it goes off (tv-audio,
-- local/bin)
local TV_AUDIO = os.getenv("HOME") .. "/.local/bin/tv-audio"

function M.toggle_tv()
	local on = not tv_wanted()
	save(on)
	apply_tv(on)
	local note = "'TV off'"
	if on then
		note = tv_120() and "'TV on' '4K at 120 Hz'"
			or "'TV on' '4K at 60 Hz. For 120 Hz, replug its HDMI cable while it is on, then toggle it again'"
	end
	hl.dispatch(hl.dsp.exec_cmd("notify-send -a Display " .. note))
	hl.dispatch(hl.dsp.exec_cmd(on and (TV_AUDIO .. " on '" .. TV:sub(6) .. "'") or (TV_AUDIO .. " off")))
end

-- any screen not named here (another machine's, a new one): its preferred mode, placed and scaled by
-- Hyprland, as in Hyprland's own default config
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

hl.monitor({ output = ASUS, mode = "1920x1080@165", position = "1920x0", scale = 1 })
hl.monitor({ output = IIYAMA, mode = "1920x1080@60", position = "3840x0", scale = 1 })
apply_tv(tv_wanted())

return M
