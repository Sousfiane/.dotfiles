-- Hyprland draws its own notifications, hyprpm's among them (plugins to be built again after an upgrade, or that failed):
-- they're sent on to the desktop's (Quickshell), which follow the theme. No event tells of one, so they're looked for
-- only in the seconds after a load of the config: that's the login, and hyprpm loading plugins (it has the config
-- loaded again). One that comes later stays Hyprland's.
local LOOK = 15000 -- ms
local EVERY = 100

local URGENT = { [0] = true, [3] = true } -- their icons: warning, error (hyprctl notify)

-- a plugin saying at each login that it loaded (the CS2 fix: "[csgo-vulkan-fix] Initialized successfully! (Anything
-- version)"): dropped, its failures aren't
local LOADED = "^%[[^%]]+%] Initialized successfully"

local function quote(text)
	return "'" .. text:gsub("'", "'\\''") .. "'"
end

-- as the session starts, Quickshell may not be there to take it yet
local function send(text, urgent)
	local from, rest = text:match("^%[([^%]]+)%]%s*(.+)$") -- "[hyprpm] Failed to load plugins"
	local command = ("notify-send -a Hyprland -u %s -- %s %s"):format(
		urgent and "critical" or "normal",
		quote(from or "Hyprland"),
		quote(rest or text)
	)
	hl.exec_cmd("for i in $(seq 20); do " .. command .. " && break; sleep 0.5; done")
end

local left = LOOK
local timer
timer = hl.timer(function()
	for _, n in ipairs(hl.notification.get()) do
		if n:is_alive() then
			local text = n:get_text()
			if not text:match(LOADED) then
				send(text, URGENT[n:get_icon()] == true)
			end
			n:dismiss()
		end
	end
	left = left - EVERY
	if left <= 0 then
		timer:set_enabled(false)
	end
end, { timeout = EVERY, type = "repeat" })
