return {
  "vim-test/vim-test",
  lazy = false,
  config = function()
    -- Inside Rex, run tests in the tab's runner pane; elsewhere in a terminal split.
    vim.g["test#custom_strategies"] = {
      rex_runner = function(cmd) require("user.rex-runner").run(cmd) end,
    }
    vim.g["test#strategy"] = require("user.rex-runner").available() and "rex_runner" or "neovim_sticky"
  end,
  keys = {
    { ";;", "<cmd>TestLast<cr>", desc = "Run last test" },
    { ";s", "<cmd>TestSuite<cr>", desc = "Run test suite" },
    { ";f", "<cmd>TestFile<cr>", desc = "Run test file" },
    { ";d", "<cmd>TestNearest<cr>", desc = "Run nearest test" },
    { ";r", function() require("user.rex-runner").focus() end, desc = "Focus Rex runner" },
  },
}
