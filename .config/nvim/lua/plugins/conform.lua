vim.pack.add({ "https://github.com/stevearc/conform.nvim" })

require("conform").setup({
  format_on_save = {},
  formatters_by_ft = {
    ["*"] = { "trim_whitespace" },
    css = { "oxfmt" },
    html = { "oxfmt" },
    javascript = { "oxfmt" },
    json = { "oxfmt" },
    jsonc = { "oxfmt" },
    lua = { "stylua" },
    markdown = { "oxfmt" },
    typescript = { "oxfmt" },
    typescriptreact = { "oxfmt" },
    yaml = { "oxfmt" },
  },
})
