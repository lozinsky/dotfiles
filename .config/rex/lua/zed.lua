local project = require("lua.project")
local shell = require("lua.shell")

rex.action({
  name = "zed_open",
  title = "Open Zed",
  run = function(ctx)
    shell.exec({ "zed", project.root(ctx) })
  end,
})
