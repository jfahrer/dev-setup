-- The server that holds the session an action was run for.
--
-- The Rex app runs every key binding on its own (home) server, the Mac's, even in a
-- session that lives on another host, such as a Docker sandbox. It then names that
-- host in ctx.server, and rex.server(name) offers the same session, block and call
-- functions as rex itself. rex.client.queue still goes to the app, but the app looks
-- up a session ID it is given (session.select) on the Mac's server only.
-- An action run with `rex do` on a server has no ctx.server: its session is local.
local M = {}

-- The Rex CLI. The server doesn't set REX_BIN_DIR, and on macOS /opt/homebrew/bin/rex is
-- another tool, so use the CLI inside the Rex app there; Linux servers (sandboxes) have
-- it at /usr/bin/rex from the Rex apt package.
M.CLI = (function()
	local mac = os.getenv("HOME")
		.. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
	local f = io.open(mac, "r")
	if f then
		f:close()
		return mac
	end
	return "/usr/bin/rex"
end)()

function M.of(ctx)
	if ctx and ctx.server then
		return rex.server(ctx.server)
	end
	return rex
end

-- The rex CLI's -S arguments for the same server (none for the local one).
function M.cli_args(ctx)
	if ctx and ctx.server then
		return { "-S", ctx.server }
	end
	return {}
end

return M
