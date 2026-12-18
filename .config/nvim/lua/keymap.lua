-- Move the current line (or selection) up/down and re-indent it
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

-- Join lines without moving the cursor
vim.keymap.set("n", "J", "mzJ`z")

-- Keep the cursor centered when scrolling half a page
vim.keymap.set("n", "<C-d>", "<C-d>zz")
vim.keymap.set("n", "<C-u>", "<C-u>zz")

-- Deleting a blank line doesn't overwrite the clipboard
vim.keymap.set("n", "dd", function()
  return vim.api.nvim_get_current_line():match("^%s*$") and '"_dd' or "dd"
end, { expr = true })

-- Copy `path:line` (or `path:start-end` in visual mode) of the current buffer
vim.keymap.set({ "n", "x" }, "<C-g>", function()
  local path = vim.fn.expand("%:.")
  if path == "" then
    return
  end
  local a, b = vim.fn.line("v"), vim.fn.line(".")
  local loc = path .. ":" .. (a == b and b or math.min(a, b) .. "-" .. math.max(a, b))
  vim.fn.setreg("+", loc)
  vim.notify(loc)
end)
