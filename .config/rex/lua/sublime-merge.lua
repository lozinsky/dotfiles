local project = require("lua.project")
local shell = require("lua.shell")

rex.action({
  name = "sublime_merge_open",
  title = "Open Sublime Merge",
  run = function()
    shell.exec({ "smerge", project.root() })
  end,
})
