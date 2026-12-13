-- Session helpers.
local server = require("lib.server")
local M = {}

local T = "com.superlogical.terminal"

-- The directories in ~/workspace and ~ on the session's server, as picker items
-- ({ id = absolute path, title = path shown with ~ }), and that server's home. The
-- worktrees in a <repo>.worktrees directory (git wt) are listed in its place.
-- lost+found, which a sandbox's workspace volume has, is left out.
local function dir_items(S, ctx)
	local items, seen, home = {}, {}, nil
	local function list(dir)
		local ok, res = pcall(S.block.call, T, "list_dir", { block_id = ctx.block_id, path = dir })
		if not (ok and res and res.status == "ok") then
			return nil
		end
		home = home or (res.home ~= "" and res.home) or nil
		local names = {}
		for _, e in ipairs(res.entries or {}) do
			if e.name ~= "lost+found" then
				names[#names + 1] = e.name
			end
		end
		table.sort(names)
		return res.path, names
	end
	local function add(path)
		if not seen[path] then
			seen[path] = true
			local title = path
			if home and path:sub(1, #home + 1) == home .. "/" then
				title = "~" .. path:sub(#home + 1)
			end
			items[#items + 1] = { id = path, title = title }
		end
	end
	for _, dir in ipairs({ "~/workspace", "~" }) do
		local path, names = list(dir)
		for _, name in ipairs(names or {}) do
			local sub = path .. "/" .. name
			local worktrees = name:match("%.worktrees$") and select(2, list(sub))
			if worktrees and #worktrees > 0 then
				for _, wt in ipairs(worktrees) do
					add(sub .. "/" .. wt)
				end
			else
				add(sub)
			end
		end
	end
	return items, home
end

-- The session name for dir: its basename (dots included), or <repo>/<branch> for a
-- worktree in <repo>.worktrees (git wt). session-picker names them the same way.
function M.session_name(dir)
	dir = dir:gsub("/+$", "")
	local parent, base = dir:match("^(.*)/([^/]+)$")
	local repo = parent and parent:match("([^/]+)%.worktrees$")
	if repo then
		return repo .. "/" .. base
	end
	return base or dir
end

-- The session named after dir on server S (M.session_name), created there in dir
-- if needed.
local function session_for_dir(S, dir)
	local name = M.session_name(dir)
	local list = S.call("session.list", {})
	for _, s in ipairs(list and list.sessions or {}) do
		if s.label == name then
			return s.session_id
		end
	end
	local created, err = S.call("session.create", {
		label = name,
		initial_windows = { { layout = { block = { flavor = T .. ".shell", options = { cwd = dir } } } } },
	})
	if not created then
		error(err, 0)
	end
	return created.session_id
end

-- The fzf picker in a floating terminal on the session's server
-- (~/.config/rex/session-picker), for apps that can't show rex.ui prompts. It can
-- only switch to the session it picks when the app's Remote Control is on.
local function fzf_picker(S, home)
	local _, err = S.session.new_layer({
		bounds = { 0.15, 0.1, 0.7, 0.6 },
		focus = true,
		layout = {
			block = {
				flavor = T .. ".shell",
				label = "session picker",
				options = { command = { (home or os.getenv("HOME")) .. "/.config/rex/session-picker" } },
			},
		},
	})
	if err ~= nil then
		error(err, 0)
	end
end

-- cmd+j: pick a directory in ~/workspace or ~ on the server of the current session
-- (the Mac, or a sandbox), then switch to the session named after it, creating it
-- there if needed (like the old tmux prefix K with `tat`). The switch comes from the
-- key press, so it works with the app's Remote Control off, but only for sessions on
-- the Mac: the app can't select another host's session by ID.
function M.pick_dir(ctx)
	local S = server.of(ctx)
	local items, home = dir_items(S, ctx)
	local res, err = rex.ui.pick({ title = "Open session for directory", items = items })
	if res == nil then
		-- A cancelled pick returns nil, "cancelled"; other errors mean this app
		-- can't show the prompt.
		if err ~= nil and not tostring(err):find("cancel") then
			fzf_picker(S, home)
		end
		return
	end
	if type(res) == "table" and res.cancelled then
		return
	end
	local dir = type(res) == "string" and res or (res.ids and res.ids[1]) or res.id
	if not dir then
		return
	end
	local sid = session_for_dir(S, dir)
	if ctx.server then
		-- The app looks up session.select IDs on the Mac's server only.
		error("Session for " .. dir .. " is ready on " .. ctx.server .. "; pick it in the sidebar", 0)
	end
	rex.client.queue("session.select", { session_id = sid })
end

return M
