-- Locking, logging out, restarting the shell.

--------------------------------------------------
-- 🔌 Session
--------------------------------------------------

-- as before sleep: started again, locked, when it doesn't answer
hl.bind(
	"SUPER + Backspace",
	hl.dsp.exec_cmd(os.getenv("HOME") .. "/.config/quickshell/scripts/lock.sh"),
	{ description = "Lock screen" }
)

hl.bind("SUPER + SHIFT + Backspace", hl.dsp.exec_cmd("uwsm stop"), { description = "Stop session / Logout" })

--------------------------------------------------
-- 🔧 Utilities
--------------------------------------------------

-- Quickshell is a user service (install/units/quickshell.service): restarted through it, so it stays one that
-- always comes back (a `qs` killed and started by hand would run outside it)
hl.bind(
	"SUPER + CTRL + SHIFT + R",
	hl.dsp.exec_cmd("systemctl --user restart quickshell"),
	{ description = "Restart Quickshell" }
)
