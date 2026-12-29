vim.pack.add({ "https://github.com/akinsho/bufferline.nvim" })

local preview

local function close_buffer(buf)
  require("mini.bufremove").delete(buf)

  vim.cmd.redrawtabline()
end

local function close_empty_buffers()
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1, bufloaded = 1 })) do
    if
      info.name == ""
      and info.hidden == 1
      and info.changed == 0
      and info.linecount == 1
      and vim.bo[info.bufnr].buftype == ""
      and vim.fn.getbufline(info.bufnr, 1)[1] == ""
    then
      vim.api.nvim_buf_delete(info.bufnr, {})
    end
  end
end

local function keep_buffer(buf)
  vim.b[buf].bufferline_keep = true

  if preview == buf then
    preview = nil

    vim.cmd.redrawtabline()
  end
end

vim.api.nvim_create_autocmd("BufEnter", {
  callback = function(ev)
    local buf = ev.buf
    local options = vim.bo[buf]

    if options.buftype ~= "" or ev.file == "" then
      return
    end

    if not options.buflisted and not vim.b[buf].bufferline_hidden then
      return
    end

    close_empty_buffers()

    if vim.b[buf].bufferline_keep then
      return
    end

    options.buflisted = true
    vim.b[buf].bufferline_hidden = nil

    if options.modified then
      keep_buffer(buf)
      return
    end

    if preview and preview ~= buf and vim.fn.buflisted(preview) == 1 then
      local is_pinned = require("bufferline.groups")._is_pinned

      if
        vim.bo[preview].modified
        or #vim.fn.win_findbuf(preview) > 0
        or (is_pinned and is_pinned({ id = preview }))
      then
        keep_buffer(preview)
      else
        vim.b[preview].bufferline_hidden = true
        vim.bo[preview].buflisted = false
      end
    end

    preview = buf
  end,
})

vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "TextChangedP", "BufWritePost", "BufLeave" }, {
  callback = function(ev)
    if preview == ev.buf and (vim.bo[ev.buf].modified or ev.event == "BufWritePost") then
      keep_buffer(ev.buf)
    end
  end,
})

vim.keymap.set("n", "<leader>bp", function()
  keep_buffer(vim.api.nvim_get_current_buf())
end, { desc = "Keep buffer open" })

require("bufferline").setup({
  options = {
    show_buffer_icons = false,
    show_close_icon = false,
    name_formatter = function(buf)
      return buf.bufnr == preview and "~ " .. buf.name or buf.name
    end,
    close_command = close_buffer,
    right_mouse_command = keep_buffer,
    middle_mouse_command = close_buffer,
  },
})
