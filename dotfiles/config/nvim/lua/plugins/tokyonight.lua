return {
  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = { style = "night" },
    keys = {
      {
        "<leader>ut",
        function()
          local theme = vim.fn.expand("~/bin/theme")
          if vim.fn.executable(theme) == 1 then
            local result = vim.system({ theme, "toggle" }, { text = true }):wait()
            if result.code ~= 0 then
              return vim.notify(result.stderr, vim.log.levels.ERROR)
            end
            vim.o.background = vim.trim(result.stdout)
          else
            vim.o.background = vim.o.background == "light" and "dark" or "light"
          end
        end,
        desc = "Toggle light/dark appearance",
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight",
    },
  },
}
