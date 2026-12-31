local project = require("lua.project")
local shell = require("lua.shell")

rex.action({
  name = "zed_open",
  title = "Open Zed",
  run = function()
    shell.exec({ "zed", project.root() })
  end,
})
