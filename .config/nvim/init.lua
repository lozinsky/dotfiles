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
vim.o.clipboard = "unnamedplus"
vim.o.termguicolors = false
vim.o.scrolloff = 10
vim.o.cursorline = true

vim.keymap.set("n", "<A-j>", "<cmd>m .+1<cr>==")
vim.keymap.set("n", "<A-k>", "<cmd>m .-2<cr>==")
vim.keymap.set("v", "<A-j>", ":m '>+1<cr>gv=gv")
vim.keymap.set("v", "<A-k>", ":m '<-2<cr>gv=gv")

-- Paste over a selection without overwriting the clipboard
vim.keymap.set("x", "p", "P")
vim.keymap.set("x", "P", "p")

-- Change the word under cursor, then `.` repeats it on the next match
vim.keymap.set("n", "<C-n>", "*Ncgn")
vim.keymap.set("x", "<C-n>", [[y/\V<C-r>=escape(@", '/\')<cr><cr>Ncgn]])

-- Substitute the word under cursor (or selection) in the whole file
vim.keymap.set("n", "<A-s>", [[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]])
vim.keymap.set("x", "<A-s>", [[y:%s/<C-r>"/<C-r>"/gI<Left><Left><Left>]])

vim.keymap.set("n", "J", "mzJ`z")
vim.keymap.set("n", "<C-d>", "<C-d>zz")
vim.keymap.set("n", "<C-u>", "<C-u>zz")

-- Deleting a blank line doesn't overwrite the clipboard
vim.keymap.set("n", "dd", function()
  return vim.api.nvim_get_current_line():match("^%s*$") and '"_dd' or "dd"
end, { expr = true })

-- Copy `path:line` (or `path:start-end` in visual mode) of the current buffer
vim.keymap.set({ "n", "x" }, "<C-g>", function()
  local path = vim.fn.expand("%:.")
  if path == "" then return end
  local a, b = vim.fn.line("v"), vim.fn.line(".")
  local loc = path .. ":" .. (a == b and b or math.min(a, b) .. "-" .. math.max(a, b))
  vim.fn.setreg("+", loc)
  vim.notify(loc)
end)

vim.api.nvim_create_autocmd("TextYankPost", {
  callback = function() vim.hl.on_yank() end,
})

vim.api.nvim_create_autocmd("PackChanged", {
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if name == "fff" and (kind == "install" or kind == "update") then
      if not ev.data.active then
        vim.cmd.packadd("fff")
      end
      require("fff.download").download_or_build_binary()
    end
  end,
})

vim.pack.add({
  "https://github.com/nvim-treesitter/nvim-treesitter",
  "https://github.com/nvim-treesitter/nvim-treesitter-textobjects",
  "https://github.com/dmtrKovalenko/fff",
  "https://github.com/nvim-tree/nvim-tree.lua",
  "https://github.com/stevearc/conform.nvim",
  "https://github.com/coder/claudecode.nvim",
  "https://github.com/folke/which-key.nvim",
})

require("which-key").setup({})

require("nvim-treesitter").install({
  "bash", "css", "html", "javascript", "json", "lua", "markdown", "python",
  "rust", "scss", "toml", "tsx", "typescript", "yaml",
})

vim.api.nvim_create_autocmd("FileType", {
  callback = function()
    pcall(vim.treesitter.start)
  end,
})

require("nvim-treesitter-textobjects").setup({
  select = { lookahead = true },
  move = { set_jumps = true },
})
for key, query in pairs({
  af = "@function.outer", ["if"] = "@function.inner",
  ac = "@class.outer", ic = "@class.inner",
  aa = "@parameter.outer", ia = "@parameter.inner",
}) do
  vim.keymap.set({ "x", "o" }, key, function()
    require("nvim-treesitter-textobjects.select").select_textobject(query, "textobjects")
  end)
end
vim.keymap.set({ "n", "x", "o" }, "]f", function()
  require("nvim-treesitter-textobjects.move").goto_next_start("@function.outer", "textobjects")
end)
vim.keymap.set({ "n", "x", "o" }, "[f", function()
  require("nvim-treesitter-textobjects.move").goto_previous_start("@function.outer", "textobjects")
end)
vim.keymap.set("n", "<A-p>", function()
  require("nvim-treesitter-textobjects.swap").swap_next("@parameter.inner")
end)
vim.keymap.set("n", "<A-P>", function()
  require("nvim-treesitter-textobjects.swap").swap_previous("@parameter.inner")
end)

vim.keymap.set("n", "ff", function() require("fff").find_files() end)
vim.keymap.set("n", "fg", function() require("fff").live_grep() end)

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

require("claudecode").setup({ terminal = { provider = "none" } })
vim.keymap.set("v", "<leader>a", "<cmd>ClaudeCodeSend<cr>")
vim.api.nvim_create_autocmd("FileType", {
  pattern = "NvimTree",
  callback = function(ev)
    vim.keymap.set("n", "<leader>a", "<cmd>ClaudeCodeTreeAdd<cr>", { buffer = ev.buf })
  end,
})

require("conform").setup({
  format_on_save = {},
  formatters_by_ft = {
    css = { "oxfmt" },
    html = { "oxfmt" },
    javascript = { "oxfmt" },
    json = { "oxfmt" },
    jsonc = { "oxfmt" },
    markdown = { "oxfmt" },
    scss = { "oxfmt" },
    typescript = { "oxfmt" },
    typescriptreact = { "oxfmt" },
    vue = { "oxfmt" },
    yaml = { "oxfmt" },
  },
})
