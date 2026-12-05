vim.pack.add({ "https://github.com/coder/claudecode.nvim" })

require("claudecode").setup({ terminal = { provider = "none" } })

vim.keymap.set("v", "<leader>a", "<cmd>ClaudeCodeSend<cr>")

vim.api.nvim_create_autocmd("FileType", {
  pattern = "NvimTree",
  callback = function(ev)
    vim.keymap.set("n", "<leader>a", "<cmd>ClaudeCodeTreeAdd<cr>", { buffer = ev.buf })
  end,
})
