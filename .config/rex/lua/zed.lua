local shell = require("lua.shell")

rex.action({
  name = "zed_open",
  title = "Open Zed",
  run = function(ctx)
    local process = assert(rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    }))

    shell.exec({ "zed" }, {
      cwd = process.foreground.cwd,
    })
  end,
})
