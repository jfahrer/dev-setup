-- Pane helpers in the style of tmux + smart-splits.nvim.
--
-- focus: when several panes border the current one in a direction, go to the one used
-- most recently, so ctrl+h then ctrl+l returns to the pane you came from. No wrapping.
-- resize: move the nearest border on that axis toward the direction.
--
-- Every function takes the action's ctx and works on the server that holds its
-- session (lib/server.lua), so the bindings work in sandbox sessions too.
local server = require("lib.server")
local M = {}

local EPS = 1e-4
-- The Rex CLI. The server doesn't set REX_BIN_DIR, and on macOS /opt/homebrew/bin/rex is
-- another tool, so use the CLI inside the Rex app there; Linux servers (sandboxes) have
-- it at /usr/bin/rex from the Rex apt package.
local REX_CLI = (function()
	local mac = os.getenv("HOME")
		.. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
	local f = io.open(mac, "r")
	if f then
		f:close()
		return mac
	end
	return "/usr/bin/rex"
end)()
local mru, tick = {}, 0 -- block_id -> last time we saw it focused

local function touch(id)
	if id then
		tick = tick + 1
		mru[id] = tick
	end
end

-- Collect every tiled pane's rect ([x, y, w, h] fractions of the window).
local function leaves(node, out)
	if node.block_id then
		out[#out + 1] = { id = node.block_id, r = node.rect }
	elseif node.split then
		leaves(node.split.before, out)
		leaves(node.split.after, out)
	end
	return out
end

local function first_leaf(node)
	while node.split do
		node = node.split.before
	end
	return node.block_id
end

-- How much a and b overlap on the span [start, start+len); <= 0 means not at all.
local function overlap(a0, al, b0, bl)
	return math.min(a0 + al, b0 + bl) - math.max(a0, b0)
end

-- Is c directly next to r in direction dir? Returns the shared edge length.
local function adjacent(r, c, dir)
	local touching
	if dir == "left" then
		touching = math.abs(c[1] + c[3] - r[1]) < EPS
	elseif dir == "right" then
		touching = math.abs(r[1] + r[3] - c[1]) < EPS
	elseif dir == "up" then
		touching = math.abs(c[2] + c[4] - r[2]) < EPS
	else
		touching = math.abs(r[2] + r[4] - c[2]) < EPS
	end
	if not touching then
		return nil
	end
	local o
	if dir == "left" or dir == "right" then
		o = overlap(r[2], r[4], c[2], c[4])
	else
		o = overlap(r[1], r[3], c[1], c[3])
	end
	if o > EPS then
		return o
	end
	return nil
end

-- The session view, the focused pane, and (when it is tiled) all tiled panes, the
-- focused pane's entry among them, and the layout tree.
local function focused_layout(S)
	local view = S.session.view({})
	local win
	for _, w in ipairs(view and view.windows or {}) do
		if w.window_id == view.active_window_id then
			win = w
		end
	end
	local cur = win and win.focused_block_id
	for _, layer in ipairs(win and win.layers or {}) do
		if layer.kind == "tiled" and layer.layout then
			local ls = leaves(layer.layout, {})
			for _, p in ipairs(ls) do
				if p.id == cur then
					return view, cur, ls, p, layer.layout
				end
			end
		end
	end
	return view, cur
end

-- Move focus one pane in dir. Returns true if focus moved.
function M.focus(ctx, dir)
	local S = server.of(ctx)
	local view, cur, panes, here = focused_layout(S)
	touch(cur)

	-- Floating or zoomed pane: let Rex decide.
	if not here or view.zoomed_block_id or view.tiled_zoomed_block_id then
		S.session.focus_direction({ direction = dir, wrap = false })
		return true
	end

	local best, best_rank
	for _, p in ipairs(panes) do
		if p.id ~= cur then
			local o = adjacent(here.r, p.r, dir)
			if o then
				-- Most recently used first, then the longest shared edge, then top/left.
				local rank = { mru[p.id] or 0, o, -(p.r[2] + p.r[1]) }
				local better = not best_rank
				if not better then
					for i = 1, 3 do
						if rank[i] ~= best_rank[i] then
							better = rank[i] > best_rank[i]
							break
						end
					end
				end
				if better then
					best, best_rank = p.id, rank
				end
			end
		end
	end

	if not best then
		return false
	end
	S.session.focus_block({ block_id = best })
	touch(best)
	return true
end

-- Move the nearest border on dir's axis toward dir by step (a fraction of that
-- split). Returns true if a border moved.
function M.resize(ctx, dir, step)
	local S = server.of(ctx)
	local view, cur, _, here, root = focused_layout(S)
	if not here then
		return false
	end
	local want = (dir == "left" or dir == "right") and "horizontal" or "vertical"
	-- Walk from the root to the pane, remembering the deepest split on this axis.
	local node, found = root, nil
	while node.split do
		local sp = node.split
		local in_before = false
		for _, p in ipairs(leaves(sp.before, {})) do
			if p.id == cur then
				in_before = true
			end
		end
		if sp.direction == want then
			found = sp
		end
		node = in_before and sp.before or sp.after
	end
	if not found then
		return false
	end
	local delta = (dir == "left" or dir == "up") and -step or step
	local ratio = math.max(0.05, math.min(0.95, (found.ratio or 0.5) + delta))
	local _, err = S.call("session.resize_pane", {
		session_id = view.session_id,
		direction = want,
		ratio = ratio,
		before_block_id = first_leaf(found.before),
		after_block_id = first_leaf(found.after),
	})
	if err ~= nil then
		error(err, 0)
	end
	return true
end

-- The focused pane's block ID (falls back to the context's block).
local function focused_block(S, ctx)
	local view = S.session.view({})
	local id = ctx and ctx.block_id
	for _, w in ipairs(view and view.windows or {}) do
		if w.window_id == view.active_window_id then
			id = w.focused_block_id or id
		end
	end
	return id
end

-- Is nvim the foreground program of the focused pane?
function M.nvim_focused(ctx)
	local S = server.of(ctx)
	local ok, res = pcall(S.block.call, "com.superlogical.terminal", "process", { block_id = focused_block(S, ctx) })
	local name = ok and res and res.foreground and res.foreground.name or ""
	return name == "nvim"
end

-- Split down unless the pane is more than max_ratio times as wide as it is tall (in
-- pixels). Full screen splits down first, then the wide halves split right, and so on.
function M.split_smart(ctx, max_ratio)
	local S = server.of(ctx)
	local dir = "down"
	local ok, s = pcall(S.block.call, "com.superlogical.terminal", "size", { block_id = focused_block(S, ctx) })
	if ok and s and s.rows and s.rows > 0 then
		local w = s.columns * (s.cell_width_px or 1)
		local h = s.rows * (s.cell_height_px or 2)
		if w > h * (max_ratio or 2) then
			dir = "right"
		end
	end
	rex.client.queue("pane.split", { direction = dir })
	return dir
end

-- The working directory to start a new shell in: the pane's reported directory, else
-- the directory of the program running in it.
local function pane_cwd(S, id)
	local T = "com.superlogical.terminal"
	local ok, p = pcall(S.block.call, T, "pwd", { block_id = id })
	local dir = ok and p and (p.path or p.pwd or p.cwd)
	if dir and dir ~= "" then
		return dir
	end
	local pok, proc = pcall(S.block.call, T, "process", { block_id = id })
	if pok and proc then
		return (proc.foreground and proc.foreground.cwd) or (proc.child and proc.child.cwd)
	end
end

-- With Autobalance Splits on, the app evens panes out right after the layout changes.
-- Set the border between before and after back to ratio once it has. Config actions
-- have no timers, so a background shell does it.
local function reassert_ratio(ctx, session_id, direction, before, after, ratio)
	local req = rex.json.encode({
		session_id = session_id,
		direction = direction,
		ratio = ratio,
		before_block_id = before,
		after_block_id = after,
	})
	-- $1 is the request; the rest are the CLI's server arguments.
	local cmd = {
		"/bin/sh",
		"-c",
		'(sleep 0.3; req=$1; shift; "$0" "$@" api call session.resize_pane "$req") >/dev/null 2>&1 &',
		REX_CLI,
		req,
	}
	for _, a in ipairs(server.cli_args(ctx)) do
		cmd[#cmd + 1] = a
	end
	rex.exec(cmd)
end

-- Runner: one full-width shell along the bottom of each tab, labelled "runner", for
-- builds, tests and servers. RUNNER_SIZE is its share of the tab's height.
local RUNNER_LABEL = "runner"
M.RUNNER_SIZE = 0.2
local came_from = {} -- window_id -> pane focused before jumping to the runner

local function active_window(view)
	for _, w in ipairs(view and view.windows or {}) do
		if w.window_id == view.active_window_id then
			return w
		end
	end
end

-- The runner in window w, and the tiled layer's layout tree.
local function find_runner(w)
	for _, layer in ipairs(w and w.layers or {}) do
		if layer.kind == "tiled" then
			for _, b in ipairs(layer.blocks or {}) do
				if b.label == RUNNER_LABEL then
					return b.block_id, layer.layout
				end
			end
			return nil, layer.layout
		end
	end
end

-- The window (tab) that holds block id.
local function window_of(view, id)
	for _, w in ipairs(view and view.windows or {}) do
		for _, layer in ipairs(w.layers or {}) do
			for _, b in ipairs(layer.blocks or {}) do
				if b.block_id == id then
					return w
				end
			end
		end
	end
end

-- Open the runner below everything in the tab, in the directory of pane cur.
-- With focus false, cur keeps the focus.
local function open_runner(S, ctx, view, w, root, cur, focus)
	local block = { flavor = "com.superlogical.terminal.shell", label = RUNNER_LABEL }
	local cwd = pane_cwd(S, cur)
	if cwd then
		block.options = { cwd = cwd }
	end
	local ratio = 1 - M.RUNNER_SIZE
	local res, err = S.call("session.new_split", {
		session_id = view.session_id,
		anchor_id = root.split and root.split.split_id or root.block_id,
		direction = "vertical",
		side = "after",
		ratio = ratio,
		focus = focus,
		layout = { block = block },
	})
	if not res then
		error(err, 0)
	end
	if focus then
		came_from[w.window_id] = cur
	end
	local runner = res.block_ids and res.block_ids[1]
	if runner then
		reassert_ratio(ctx, view.session_id, "vertical", first_leaf(root), runner, ratio)
	end
	return runner
end

-- cmd+shift+i: open the runner, or focus it if this tab has one.
function M.runner_open(ctx)
	local S = server.of(ctx)
	local view = S.session.view({})
	local w = active_window(view)
	local runner, root = find_runner(w)
	if not root then
		return
	end
	if runner then
		if w.focused_block_id ~= runner then
			came_from[w.window_id] = w.focused_block_id
			S.session.focus_block({ block_id = runner })
		end
	else
		open_runner(S, ctx, view, w, root, focused_block(S, ctx), true)
	end
end

-- Type command into the runner of the tab that holds ctx.block_id (the pane the
-- action was run for, e.g. `rex do -b "$REX_BLOCK" runner_run`), opening the runner
-- without taking the focus if the tab has none. Used by vim-test in nvim.
function M.runner_run(ctx, command)
	local S = server.of(ctx)
	local view = S.session.view({})
	local from = ctx and ctx.block_id or focused_block(S, ctx)
	local w = window_of(view, from) or active_window(view)
	local runner, root = find_runner(w)
	if not root then
		error("runner_run: no tiled layout in this tab", 0)
	end
	if not runner then
		runner = open_runner(S, ctx, view, w, root, from, false)
	end
	if not runner then
		error("runner_run: could not open the runner", 0)
	end
	S.block.call("com.superlogical.terminal", "write", { block_id = runner, data = command .. "\r" })
	return runner
end

-- cmd+': focus the runner zoomed to fill the tab (opening it if needed). In the
-- zoomed runner, restore the layout and go back to the pane you came from.
function M.runner_toggle(ctx)
	local S = server.of(ctx)
	local view = S.session.view({})
	local w = active_window(view)
	local runner, root = find_runner(w)
	if not root then
		return
	end
	local sid = view.session_id
	local zoomed = w.tiled_zoomed_block_id or w.zoomed_block_id or view.tiled_zoomed_block_id or view.zoomed_block_id

	if runner and w.focused_block_id == runner and zoomed == runner then
		S.call("session.zoom_block", { session_id = sid, block_id = runner, zoom = false })
		local back = came_from[w.window_id]
		local ok = back and pcall(S.session.focus_block, { block_id = back })
		if not ok then
			-- The pane we came from is gone: go to the one above the runner.
			S.session.focus_direction({ direction = "up", wrap = false })
		end
		return
	end

	if not runner then
		runner = open_runner(S, ctx, view, w, root, focused_block(S, ctx), true)
	elseif w.focused_block_id ~= runner then
		came_from[w.window_id] = w.focused_block_id
	end
	if runner then
		local _, err = S.call("session.zoom_block", { session_id = sid, block_id = runner, zoom = true })
		if err ~= nil then
			error(err, 0)
		end
	end
end

-- Rotate the split around the focused pane: stacked becomes side by side and back,
-- keeping the order and sizes. Works when the pane's neighbour in that split is a
-- single pane (Rex can only place a pane beside another pane, not beside a group).
function M.rotate(ctx)
	local S = server.of(ctx)
	local view, cur, _, here, root = focused_layout(S)
	if not here then
		return false
	end
	-- Find the split directly above the focused pane.
	local parent, node = nil, root
	while node.split do
		local sp = node.split
		if sp.before.block_id == cur or sp.after.block_id == cur then
			parent = sp
			break
		end
		local in_before = false
		for _, p in ipairs(leaves(sp.before, {})) do
			if p.id == cur then
				in_before = true
			end
		end
		node = in_before and sp.before or sp.after
	end
	if not parent then
		return false
	end
	local cur_before = parent.before.block_id == cur
	local other = cur_before and parent.after or parent.before
	local dir = parent.direction == "vertical" and "horizontal" or "vertical"
	local ratio = parent.ratio or 0.5
	local sid = view.session_id

	local function check(res, err)
		if err ~= nil or res == nil then
			error(err, 0)
		end
		return res
	end

	if other.block_id then
		-- A single pane: place it beside this one in the other direction.
		check(S.call("session.move_block", {
			session_id = sid,
			block_id = other.block_id,
			anchor_block_id = cur,
			direction = dir,
			side = cur_before and "after" or "before",
			ratio = ratio,
		}))
	else
		-- A group: Rex can place a pane beside a pane but not beside a group, though it
		-- can create one there. Open a placeholder beside the group, swap this pane into
		-- its place, and close the placeholder (now where this pane was).
		local res = check(S.call("session.new_split", {
			session_id = sid,
			anchor_id = other.split.split_id,
			direction = dir,
			side = cur_before and "before" or "after",
			ratio = ratio,
			layout = { block = { flavor = "com.superlogical.terminal.shell", label = "rotate" } },
		}))
		local placeholder = res.block_ids[1]
		check(S.call("session.swap_blocks", { session_id = sid, block_id = cur, other_block_id = placeholder }))
		check(S.call("block.close", { session_id = sid, block_id = placeholder, undoable = false }))
	end

	S.session.focus_block({ block_id = cur })
	local before, after = cur, other.block_id or first_leaf(other)
	if not cur_before then
		before, after = after, cur
	end
	reassert_ratio(ctx, sid, dir, before, after, ratio)
	return true
end

return M
