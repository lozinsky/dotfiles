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

local stable = vim.version.range("*")

function stable:has(version)
  return version.prerelease == nil
end

vim.pack.add({
  { src = "https://github.com/dmtrKovalenko/fff", version = stable },
})

vim.keymap.set("n", "ff", function()
  require("fff").find_files()
end)
vim.keymap.set("n", "fg", function()
  require("fff").live_grep()
end)
