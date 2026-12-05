vim.pack.add({ "https://github.com/nvim-tree/nvim-tree.lua" })

require("nvim-tree").setup({
  view = { side = "right", signcolumn = "no" },
  update_focused_file = { enable = true },
  renderer = {
    root_folder_label = false,
    highlight_git = "name",
    icons = {
      show = { file = false, folder = false, git = false },
      glyphs = { folder = { arrow_closed = "›", arrow_open = "⌄" } },
    },
  },
})

vim.keymap.set("n", "<leader>e", "<cmd>NvimTreeToggle<cr>")

vim.api.nvim_create_autocmd("VimEnter", {
  callback = function()
    require("nvim-tree.api").tree.toggle({ focus = false })
  end,
})
