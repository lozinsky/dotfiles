local shell = require("lua.shell")

rex.action({
  name = "sublime_merge_open",
  title = "Open Sublime Merge",
  run = function(ctx)
    local process = assert(rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    }))

    shell.exec({ "smerge" }, {
      cwd = process.foreground.cwd,
    })
  end,
})
