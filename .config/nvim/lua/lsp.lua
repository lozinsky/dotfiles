vim.lsp.enable("lua_ls")

vim.o.completeopt = "menuone,noselect,popup"

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)

    if client and client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})

-- Show hover docs for the word under the mouse after a short pause
vim.o.mousemoveevent = true

local timer = assert(vim.uv.new_timer())
local hover_win, hover_key

local function show_hover(pos, key)
  local buf = vim.api.nvim_win_get_buf(pos.winid)
  local params = function(client)
    return {
      textDocument = vim.lsp.util.make_text_document_params(buf),
      position = vim.pos.mark(buf, pos.line, pos.column - 1):to_lsp(client.offset_encoding),
    }
  end

  vim.lsp.buf_request_all(buf, "textDocument/hover", params, function(results)
    if hover_key ~= key then
      return
    end

    local lines = {}

    for _, res in pairs(results) do
      if res.result and res.result.contents then
        vim.list_extend(lines, vim.lsp.util.convert_input_to_markdown_lines(res.result.contents))
      end
    end

    if #table.concat(lines) > 0 then
      _, hover_win = vim.lsp.util.open_floating_preview(lines, "markdown", {
        relative = "mouse",
        border = "rounded",
        focus_id = "mouse_hover",
        max_width = 80,
      })
    end
  end)
end

vim.keymap.set({ "n", "i" }, "<MouseMove>", function()
  local pos = vim.fn.getmousepos()

  if hover_win and pos.winid == hover_win then
    return
  end

  local key

  if pos.line > 0 and vim.api.nvim_win_get_config(pos.winid).relative == "" then
    local buf = vim.api.nvim_win_get_buf(pos.winid)
    local text = vim.api.nvim_buf_get_lines(buf, pos.line - 1, pos.line, false)[1] or ""

    if text:sub(pos.column, pos.column):match("[%w_]") and #vim.lsp.get_clients({ bufnr = buf }) > 0 then
      key = table.concat({ pos.winid, pos.line, text:sub(1, pos.column):find("[%w_]*$") }, ":")
    end
  end

  if key == hover_key then
    return
  end

  hover_key = key
  timer:stop()

  if hover_win and vim.api.nvim_win_is_valid(hover_win) then
    vim.api.nvim_win_close(hover_win, true)
  end

  hover_win = nil

  if key then
    timer:start(
      500,
      0,
      vim.schedule_wrap(function()
        if hover_key == key then
          show_hover(pos, key)
        end
      end)
    )
  end
end)
