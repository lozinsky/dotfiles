local shell = require("lua.shell")

rex.action({
  name = "zed_open",
  title = "Open Zed",
  run = function(ctx)
    local process = rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    })
    local r, err = shell.exec({ "zed" }, {
      cwd = process.foreground.cwd,
    })

    if r == nil then
      error(err, 0)
    end
  end,
})
