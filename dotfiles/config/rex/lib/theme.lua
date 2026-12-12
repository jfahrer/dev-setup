-- Theme toggle, same as ~/bin/tt: ~/bin/theme switches macOS between light and dark,
-- and updates nvim, opencode and codex (the dark-notify login agent does the same
-- when macOS switches any other way). Rex follows macOS with its color scheme on Auto,
-- showing TokyoNight Day or Night. Run from a key press, this can set Rex's own
-- settings without Remote Control.
local M = {}

M.light = "TokyoNight Day"
M.dark = "TokyoNight Night"

function M.toggle()
	local script = os.getenv("HOME") .. "/bin/theme"
	local f = io.open(script, "r")
	if not f then
		-- ~/bin/theme is macOS-only (tag-macos). On a sandbox's server, toggle on the Mac.
		error("theme toggle needs " .. script .. ", which only the Mac has", 0)
	end
	f:close()
	local res = rex.exec({ script, "toggle" })
	local mode = res and res.stdout and res.stdout:match("^%s*(%a+)")
	if not (res and res.ok) or (mode ~= "light" and mode ~= "dark") then
		error("~/bin/theme toggle failed (" .. tostring(res and res.code) .. "): " .. tostring(res and res.stderr), 0)
	end
	rex.client.queue("client.setting.themes.light.palette", { value = M.light })
	rex.client.queue("client.setting.themes.dark.palette", { value = M.dark })
	rex.client.queue("client.setting.interface.appearance.scheme", { value = "auto" })
end

return M
