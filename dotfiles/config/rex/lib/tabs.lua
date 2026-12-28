-- tmux's last-window for Rex, which has no such action: go back to the tab you were
-- in before this one. The app keeps its own selected tab, so ask the client that
-- pressed the key to show it (session.select). Works on the server that holds the
-- session (lib/server.lua), so sandbox sessions too.
local server = require("lib.server")
local M = {}

local function current_view(S)
	local view, err = S.session.view({})
	if not view then
		error(err, 0)
	end
	return view
end

-- Show window target in the app. session.select finds sessions on the Mac's server
-- only, so for a session on another host (ctx.server) step through the session's tabs
-- from the one shown (view.active_window_id) with the app's relative tab moves, which
-- stay inside the session within its first and last tab. (client.tab.goto counts
-- the tabs of every session.)
local function select_window(ctx, view, target)
	if ctx and ctx.server then
		local from, to
		for i, w in ipairs(view.windows or {}) do
			if w.window_id == view.active_window_id then
				from = i
			end
			if w.window_id == target then
				to = i
			end
		end
		if from and to then
			local action = to > from and "client.tab.next" or "client.tab.previous"
			for _ = 1, math.abs(to - from) do
				rex.client.queue(action)
			end
		end
		return
	end
	rex.client.queue("session.select", { session_id = view.session_id, window_id = target })
end

-- tmux's last-window: the tab you were in before this one (focus history).
function M.last(ctx)
	local S = server.of(ctx)
	local view = current_view(S)
	local res, herr = S.call("focus_history.reverse", {
		session_id = view.session_id,
		not_window_id = view.active_window_id,
	})
	if not res then
		error(herr, 0)
	end
	if res.reversed and res.window_id then
		select_window(ctx, view, res.window_id)
	end
end

return M
