-- smart-splits.nvim backend (protocol 3) for the Rex terminal multiplexer.
-- At the edge of nvim's own windows, ctrl+h/j/k/l and alt+h/j/k/l hand over to Rex
-- through the pane_focus and pane_resize_border actions in ~/.config/rex/init.lua.
-- Rex sends those keys to nvim when nvim is the focused pane's foreground process.

local function rex(args)
  local bin = vim.env.REX_BIN_DIR and (vim.env.REX_BIN_DIR .. '/rex') or 'rex'
  local cmd = { bin }
  vim.list_extend(cmd, args)
  local ok, res = pcall(function()
    return vim.system(cmd, { text = true }):wait(2000)
  end)
  if not ok or not res or res.code ~= 0 then
    return nil
  end
  local out = vim.trim(res.stdout or '')
  if out == '' then
    return nil
  end
  local decoded, v = pcall(vim.json.decode, out)
  return decoded and v or nil
end

---@type SmartSplitsBackend
local M = {
  name = 'rex',
  protocol_version = '^3.0.0',
}

function M.detect()
  return vim.env.REX_BLOCK ~= nil
end

-- Rex's pane_focus stops at the edge; it neither wraps nor splits, so
-- opts.at_edge is left to smart-splits.
function M.move(direction, _)
  local res = rex({ 'do', 'pane_focus', 'direction=' .. direction })
  return type(res) == 'table' and res.moved == true
end

-- opts.amount is in cells; Rex moves the border by 5% of the split, like alt+h/j/k/l.
function M.resize(direction, _)
  local res = rex({ 'do', 'pane_resize_border', 'direction=' .. direction })
  return type(res) == 'table' and res.resized == true
end

return M
