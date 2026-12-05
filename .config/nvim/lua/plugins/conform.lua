vim.pack.add({ "https://github.com/stevearc/conform.nvim" })

require("conform").setup({
  format_on_save = {},
  formatters_by_ft = {
    css = { "oxfmt" },
    html = { "oxfmt" },
    javascript = { "oxfmt" },
    json = { "oxfmt" },
    jsonc = { "oxfmt" },
    lua = { "stylua" },
    markdown = { "oxfmt" },
    scss = { "oxfmt" },
    typescript = { "oxfmt" },
    typescriptreact = { "oxfmt" },
    vue = { "oxfmt" },
    yaml = { "oxfmt" },
  },
})
