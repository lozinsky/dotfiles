vim.pack.add({ "https://github.com/akinsho/bufferline.nvim" })

local close_buffer = require("mini.bufremove").delete

require("bufferline").setup({
  options = {
    show_buffer_icons = false,
    show_close_icon = false,
    close_command = close_buffer,
    right_mouse_command = close_buffer,
    middle_mouse_command = close_buffer,
  },
})
