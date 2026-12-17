vim.g.mapleader = " "
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

vim.o.number = true
vim.o.signcolumn = "yes"
vim.o.expandtab = true
vim.o.shiftwidth = 2
vim.o.tabstop = 2
vim.o.linebreak = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.undofile = true
vim.o.swapfile = false
vim.o.clipboard = "unnamedplus"
vim.o.termguicolors = true
vim.o.scrolloff = 10
vim.o.cursorline = true

vim.cmd.colorscheme("gatito")

vim.api.nvim_create_autocmd({ "TextYankPost", "TextPutPost" }, {
  callback = function()
    vim.hl.hl_op()
  end,
})

-- Reload files changed outside (another Nvim, Claude) when coming back
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter" }, {
  command = "checktime",
})
