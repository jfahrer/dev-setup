-- Session helpers.
local server = require("lib.server")
local M = {}

local T = "com.superlogical.terminal"

-- The directories in ~/workspace, ~/co (work machines) and ~ on the session's
-- server, as picker items
-- ({ id = absolute path, title = path shown with ~ }). The worktrees in a
-- <repo>.worktrees directory (Workmux) are listed in its place. lost+found,
-- which a sandbox's workspace volume has, is left out. A directory that doesn't
-- exist on the server is skipped.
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
	for _, dir in ipairs({ "~/workspace", "~/co", "~" }) do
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
	return items
end

-- The session name for dir: its basename (dots included), or <repo>/<branch> for a
-- worktree in <repo>.worktrees (Workmux).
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

-- Open a new session for dir on another host (ctx.server). The app can't select a
-- session there by ID, but shows one it creates itself with New Session, on the
-- current host. So start scripts/show-new-session on the Mac, which waits for that
-- session and puts a shell in dir in it, and ask the app for New Session. The
-- queued action only runs once this returns, so the helper has to wait for it
-- outside the action. A session already open for dir is left alone: this opens
-- another one.
local function show_on_host(ctx, S, dir)
	local home = os.getenv("HOME") or ""
	local config = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
	local data = os.getenv("XDG_DATA_HOME") or (home .. "/.local/share")
	local shims = (os.getenv("MISE_DATA_DIR") or (data .. "/mise")) .. "/shims"
	local argv = { config .. "/rex/scripts/show-new-session", ctx.server, M.session_name(dir), dir }
	local list = S.call("session.list", {})
	for _, s in ipairs(list and list.sessions or {}) do
		argv[#argv + 1] = s.session_id
	end
	local h, err = rex.exec.start(argv, {
		detach = true,
		env = { PATH = table.concat({ shims, "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin" }, ":") },
	})
	if not h then
		error("show-new-session did not start: " .. tostring(err), 0)
	end
	rex.client.queue("session.new")
end

-- cmd+j: pick a directory in ~/workspace, ~/co or ~ on the server of the current session
-- (the Mac, or a sandbox). On the Mac, switch to the session named after it, creating
-- it if needed (like the old tmux prefix K with `tat`); the switch comes from the key
-- press, so it works with the app's Remote Control off. On another host, always open
-- a new session for it (show_on_host).
function M.pick_dir(ctx)
	local S = server.of(ctx)
	local res, err = rex.ui.pick({ title = "Open session for directory", items = dir_items(S, ctx) })
	if res == nil then
		-- A cancelled pick returns nil, "cancelled".
		if err ~= nil and not tostring(err):find("cancel") then
			error(err, 0)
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
	if ctx.server then
		show_on_host(ctx, S, dir)
		return
	end
	rex.client.queue("session.select", { session_id = session_for_dir(S, dir) })
end

-- Run the Rex CLI on the Mac against its own server, and return its JSON output.
-- In a sandbox session, rex.call goes to the sandbox, and the Mac's server has no
-- label for rex.server, but rex.exec always runs on the Mac.
local function mac_rex(args)
	local argv = { server.CLI }
	for _, a in ipairs(args) do
		argv[#argv + 1] = a
	end
	local res = rex.exec(argv)
	if not (res and res.ok) then
		error("rex " .. args[1] .. ": " .. tostring(res and res.stderr), 0)
	end
	return rex.json.decode(res.stdout)
end

-- ctrl+space c: start the Mac's caffeinate session, which keeps the Mac awake while
-- it runs, unless it is already running. Always on the Mac, also from a sandbox
-- session, and without switching to it. Ctrl-C in it ends caffeinate, and with it
-- the session.
function M.caffeinate(ctx)
	for _, s in ipairs(mac_rex({ "ls", "--json" }).sessions or {}) do
		if s.label == "caffeinate" then
			return
		end
	end
	mac_rex({
		"new", "caffeinate", "--window", "caffeinate", "--shell=none", "--json",
		"--", "/usr/bin/caffeinate", "/usr/bin/tail", "-f", "/dev/null",
	})
end

return M
