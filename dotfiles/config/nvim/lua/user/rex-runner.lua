-- Run commands in the Rex "runner" pane of the current tab (see runner_run and
-- runner_open in ~/.config/rex). Used as a vim-test strategy.
local M = {}

local function rex(args)
  local bin = vim.env.REX_BIN_DIR and (vim.env.REX_BIN_DIR .. "/rex") or "rex"
  local cmd = { bin, "do", "-b", vim.env.REX_BLOCK }
  vim.list_extend(cmd, args)
  local res = vim.system(cmd, { text = true }):wait(5000)
  if res.code ~= 0 then
    vim.notify("rex: " .. vim.trim(res.stderr or ""), vim.log.levels.ERROR)
  end
end

function M.available() return vim.env.REX_BLOCK ~= nil end

-- Type cmd into the runner, opening it below this tab without leaving nvim.
function M.run(cmd) rex({ "runner_run", "--args", vim.json.encode({ command = cmd }) }) end

-- Open the runner, or focus it if this tab has one.
function M.focus() rex({ "runner_open" }) end

return M
