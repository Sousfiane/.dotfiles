-- a function of the shell (menus, volume, media): a custom event that Quickshell runs (services/util/Binds.qml).
-- The same as `qs ipc call <target> <function>`, which would start a Quickshell at each press
local function shell(...)
	return hl.dsp.event("qs," .. table.concat({ ... }, ","))
end

return shell
