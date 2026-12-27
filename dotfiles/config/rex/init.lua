-- Rex bindings use ctrl+space as the prefix.
-- Keys and actions live here; the helpers behind them are in lib/.
local tabs = require("lib.tabs")
local panes = require("lib.panes")
local theme = require("lib.theme")
local sessions = require("lib.sessions")

-- Prefix twice sends ctrl+space through to the program.
rex.bind("ctrl+space>ctrl+space", "pane.send_key", { key = "ctrl+space" })

-- Tabs, kept inside the current session like tmux windows (client.tab.next/previous
-- run on into other sessions).

-- Next/previous tab, wrapping around.
rex.action({
	name = "tab_next_in_session",
	title = "Next Tab in Session",
	run = function(ctx, args)
		tabs.cycle(ctx, 1)
	end,
})
rex.action({
	name = "tab_previous_in_session",
	title = "Previous Tab in Session",
	run = function(ctx, args)
		tabs.cycle(ctx, -1)
	end,
})
rex.bind("ctrl+space>j", "tab_next_in_session")
rex.bind("ctrl+space>ctrl+j", "tab_next_in_session")
rex.bind("ctrl+space>k", "tab_previous_in_session")
rex.bind("ctrl+space>ctrl+k", "tab_previous_in_session")

-- tmux's prefix 1..9 (base-index 1): go to that tab of the current session.
rex.action({
	name = "tab_goto_in_session",
	title = "Go to Tab in Session",
	args = { index = "number" },
	run = function(ctx, args)
		tabs.jump(ctx, args.index)
	end,
})
for i = 1, 9 do
	rex.bind("ctrl+space>" .. i, "tab_goto_in_session", { index = i })
end

-- prefix l / C-l: tmux's last-window, toggling between this tab and the previous one.
rex.action({
	name = "tab_last_in_session",
	title = "Last Tab in Session",
	run = function(ctx, args)
		tabs.last(ctx)
	end,
})
rex.bind("ctrl+space>l", "tab_last_in_session")
rex.bind("ctrl+space>ctrl+l", "tab_last_in_session")

-- Panes.
--
--   cmd+enter         split, down first (right once the pane is very wide)
--   cmd+i             split down
--   cmd+shift+i       open the runner (a shell along the bottom of the tab) or focus it
--   cmd+o             split right
--   cmd+shift+o       rotate the split (stacked <-> side by side)
--   cmd+r             rename the tab
--   cmd+shift+r       rename the session
--   cmd+'             runner, zoomed; from the zoomed runner, back to the previous pane
--   ctrl+h/j/k/l      focus (with memory, no wrapping; passes through to nvim)
--   cmd+shift+h/j/k/l move the pane
--   alt+h/j/k/l       resize (passes through to nvim)
--   cmd+b             move the pane to a new tab (tmux break-pane)

-- Splitting.
rex.action({
	name = "pane_split_smart",
	title = "Split Pane (Down First)",
	run = function(ctx, args)
		panes.split_smart(ctx, 2) -- right only when more than 2x as wide as tall
	end,
})
rex.action({
	name = "runner_open",
	title = "Open Runner",
	run = function(ctx, args)
		panes.runner_open(ctx)
	end,
})
rex.action({
	name = "runner_toggle",
	title = "Focus Runner",
	run = function(ctx, args)
		panes.runner_toggle(ctx)
	end,
})
rex.bind("cmd+enter", "pane_split_smart") -- replaces Rex's Best Fit (right first)
rex.bind("cmd+i", "pane.split", { direction = "down" })
rex.bind("cmd+shift+i", "runner_open")
rex.bind("cmd+o", "pane.split", { direction = "right" })

rex.action({
	name = "pane_rotate",
	title = "Rotate Split",
	run = function(ctx, args)
		return { rotated = panes.rotate(ctx) }
	end,
})
rex.bind("cmd+shift+o", "pane_rotate")

rex.bind("cmd+r", "client.tab.rename")
rex.bind("cmd+shift+r", "session.rename")

rex.bind("cmd+'", "runner_toggle")

-- Type a command into this tab's runner without leaving the current pane (vim-test in
-- nvim runs `rex do -b "$REX_BLOCK" runner_run --args '{"command": ...}'`).
rex.action({
	name = "runner_run",
	title = "Run in Runner",
	args = { command = "string" },
	run = function(ctx, args)
		return { runner = panes.runner_run(ctx, args.command) }
	end,
})

-- Focus, move, resize (smart-splits style, no prefix). When nvim is the
-- focused program, ctrl/alt+h/j/k/l go to nvim, and smart-splits.nvim hands them back
-- at the edge of nvim's own windows through the pane_focus / pane_resize_border
-- actions below (~/.config/nvim/lua/user/smart-splits-rex.lua).
local DIRS = { h = "left", j = "down", k = "up", l = "right" }
for key, dir in pairs(DIRS) do
	rex.bind("ctrl+" .. key, function(ctx, ev)
		if panes.nvim_focused(ctx) then
			return false
		end
		panes.focus(ctx, dir)
		return true
	end)
	rex.bind("cmd+shift+" .. key, "pane.move." .. dir)
	rex.bind("alt+" .. key, function(ctx, ev)
		if panes.nvim_focused(ctx) then
			return false
		end
		panes.resize(ctx, dir, 0.05)
		return true
	end)
end

-- Like tmux's break-pane -d.
rex.bind("cmd+b", "pane.move_to_new_tab")

rex.action({
	name = "pane_focus",
	title = "Focus Pane (with memory)",
	args = { direction = "string" },
	run = function(ctx, args)
		return { moved = panes.focus(ctx, args.direction) }
	end,
})
rex.action({
	name = "pane_resize_border",
	title = "Resize Pane Border",
	args = { direction = "string", step = "number?" },
	run = function(ctx, args)
		return { resized = panes.resize(ctx, args.direction, args.step or 0.05) }
	end,
})

-- cmd+f: copy mode with a search prompt, searching up from the bottom (like tmux's
-- prefix [ then ?). n / N repeat the search up / down. Replaces Rex's Find… bar.
rex.action({
	name = "copy_mode_search",
	title = "Search in Copy Mode",
	run = function(ctx, args)
		rex.client.queue("pane.copy_mode.enter")
		rex.client.queue("pane.copy_mode.search", { direction = "backward" })
	end,
})
rex.bind("cmd+f", "copy_mode_search")

-- Theme: same as ~/bin/tt (lib/theme.lua).
rex.action({
	name = "theme_toggle",
	title = "Toggle Theme",
	run = function(ctx, args)
		theme.toggle()
	end,
})
rex.bind("ctrl+space>t", "theme_toggle")

-- Sessions.

-- cmd+j: directory picker that opens or creates a session, on the Mac or in a
-- sandbox (lib/sessions.lua).
rex.action({
	name = "session_from_dir",
	title = "Open Session for Directory",
	run = function(ctx, args)
		sessions.pick_dir(ctx)
	end,
})
rex.bind("cmd+j", "session_from_dir")

-- ctrl+space c: start a session running caffeinate, so the Mac doesn't sleep
-- (lib/sessions.lua).
rex.action({
	name = "session_caffeinate",
	title = "Keep Mac Awake (caffeinate)",
	run = function(ctx, args)
		sessions.caffeinate(ctx)
	end,
})
rex.bind("ctrl+space>c", "session_caffeinate")

-- cmd+[ / cmd+]: previous / next session in the sidebar.
rex.bind("cmd+[", "session.previous")
rex.bind("cmd+]", "session.next")

-- Neovim after a Rex or sandbox restart. Neovim reports nothing, so Rex detects it
-- in the foreground. With no arguments, use `run` to load LazyVim's persistence
-- session for that directory. With a file path, trust only paths under the home
-- directory and let Rex replay the original command so the path is preserved.
-- Persistence saves on exit, also on the SIGHUP a restart sends. Two Neovims in one
-- directory share that session.
rex.set("resume.trust.nvim", {
	command = { "nvim" },
	detect = true,
	run = { "nvim", "+lua require('persistence').load()" },
})
rex.set("resume.trust.nvim-arg", {
	command = { "nvim", rex.match.under("~") },
	detect = true,
})

-- Codex after a Rex or sandbox restart. Once a chat is saved, Codex reports
-- `<its real path> resume <uuid>`, but Rex 1.0.1 checks a reported path only
-- against rules that name that path, not against the built-in `codex` rule. So
-- name every Codex mise has installed; script/lib/mise.sh reloads this file after
-- mise installs one. A report no rule trusts also stops the detection below.
local mise_data = os.getenv("MISE_DATA_DIR")
	or (os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")) .. "/mise"
local codex_paths = {}
local found = rex.exec({ "find", mise_data .. "/installs/aqua-openai-codex", "-mindepth", "1", "-maxdepth", "1", "-type", "d" })
for dir in (found and found.stdout or ""):gmatch("[^\n]+") do
	table.insert(codex_paths, dir .. "/bin/codex")
end
if #codex_paths > 0 then
	rex.set("resume.trust.codex-mise", { command = { codex_paths, "resume", rex.match.uuid } })
end

-- Codex reports nothing before its first chat is saved, or when its own sandbox
-- could write its executable, as with danger-full-access in sandboxes
-- (agents/codex/sandbox.toml). opencode 2.5 never reports. Rex then detects a
-- plain `codex` or `opencode` in the foreground and resumes the latest chat in its
-- directory (opencode: in its project). Two in one directory come back as the
-- same chat; one started with flags doesn't come back.
rex.set("resume.trust.codex-last", { command = { "codex" }, detect = true, run = { "codex", "resume", "--last" } })
rex.set("resume.trust.opencode-last", {
	command = { "opencode" },
	detect = true,
	run = { "opencode", "--continue" },
})

-- sbx's interactive mode (`sbx` with no arguments) after a Rex restart. sbx reports
-- nothing, so Rex detects it in the foreground and starts it again.
rex.set("resume.trust.sbx", { command = { "sbx" }, detect = true })

-- Leaf: its command palette actions (Leaf: Review Diff, Open Document…, Open
-- Browser, ...). script/reconcile installs Leaf's own plugin outside this repository
-- (script/lib/agents.sh), for the locked Leaf version. The actions run `leaf` from
-- the mise shims, first in their PATH. In a session on a sandbox, the actions run
-- leaf in the sandbox. Missing until the first reconcile.
do
	local home = os.getenv("HOME") or ""
	local data = os.getenv("XDG_DATA_HOME") or (home .. "/.local/share")
	local shims = (os.getenv("MISE_DATA_DIR") or (data .. "/mise")) .. "/shims"
	local ok, leaf = pcall(dofile, data .. "/dev-setup/leaf-rex/plugins/leaf/init.lua")
	if ok then
		leaf.setup({
			path = table.concat({ shims, home .. "/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin" }, ":"),
		})
	end
end
