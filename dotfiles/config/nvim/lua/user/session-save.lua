-- Save the persistence.nvim session while Neovim runs, not only when it exits.
-- Rex starts Neovim again after a restart and loads this session
-- (dotfiles/config/rex/init.lua), but a sandbox stop kills Neovim without
-- warning, so the save on exit never happens.
local M = {}

local timer = assert(vim.uv.new_timer())

-- persistence.nvim's own check on exit: at least one file buffer.
local function has_file_buffer()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.bo[buf].buftype == ""
      and vim.api.nvim_buf_get_name(buf) ~= ""
      and not vim.tbl_contains({ "gitcommit", "gitrebase", "jj" }, vim.bo[buf].filetype)
    then
      return true
    end
  end
  return false
end

local function save()
  -- Not loaded yet means no file was opened; stopped means the user turned it off.
  local persistence = package.loaded["persistence"]
  if persistence and persistence.active() and has_file_buffer() then
    pcall(persistence.save)
  end
end

function M.setup()
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "WinClosed", "TabClosed", "FocusLost" }, {
    group = vim.api.nvim_create_augroup("user_session_save", { clear = true }),
    callback = function() timer:start(2000, 0, vim.schedule_wrap(save)) end,
  })
end

return M
