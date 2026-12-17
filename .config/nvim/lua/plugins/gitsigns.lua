vim.pack.add({ "https://github.com/lewis6991/gitsigns.nvim" })

require("gitsigns").setup({})

vim.keymap.set("n", "<leader>gb", "<cmd>Gitsigns blame_line full=true<cr>", { desc = "Blame line" })
vim.keymap.set("n", "<leader>gB", "<cmd>Gitsigns blame<cr>", { desc = "Blame file" })

local function open_commit(win)
  local buf = vim.api.nvim_win_get_buf(win)
  local path = vim.api.nvim_buf_get_name(buf)
  local lnum = vim.api.nvim_win_get_cursor(win)[1]
  local dir = vim.fs.dirname(path)
  local blame = vim
    .system({ "git", "blame", "--porcelain", "-L", lnum .. "," .. lnum, "--", path }, { cwd = dir })
    :wait()
  local sha = blame.code == 0 and blame.stdout:match("^(%x+)")

  if not sha or sha:match("^0+$") then
    vim.notify("No commit for this line", vim.log.levels.WARN)
    return
  end

  local remote = vim.system({ "git", "remote", "get-url", "origin" }, { cwd = dir }):wait().stdout:gsub("%s+$", "")
  local host, repo = remote:match("^%w+://[^@/]*@?([^/:]+)[:%d]*/(.-)%.git$")

  if not host then
    host, repo = remote:match("^[^@]+@([^:]+):(.-)%.git$")
  end

  if not host then
    host, repo = remote:match("^https?://([^/]+)/(.-)/?$")
  end

  if not host then
    vim.notify("Unknown remote: " .. remote, vim.log.levels.ERROR)
    return
  end

  local route = host == "github.com" and "/commit/" or "/-/commit/"

  vim.ui.open("https://" .. host .. "/" .. repo .. route .. sha)
end

vim.keymap.set("n", "<leader>go", function()
  open_commit(0)
end, { desc = "Open line commit on remote" })

vim.api.nvim_create_autocmd("FileType", {
  pattern = "gitsigns-blame",
  callback = function(ev)
    vim.keymap.set("n", "o", function()
      local lnum = vim.api.nvim_win_get_cursor(0)[1]
      local src = vim.fn.win_getid(vim.fn.winnr("l"))

      vim.api.nvim_win_set_cursor(src, { lnum, 0 })
      open_commit(src)
    end, { buffer = ev.buf, desc = "Open commit on remote" })
  end,
})
