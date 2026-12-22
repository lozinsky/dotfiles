local shell = require("lua.shell")

rex.action({
  name = "sublime_merge_open",
  title = "Open Sublime Merge",
  run = function(ctx)
    local process = rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    })
    local r, err = shell.exec({ "smerge" }, {
      cwd = process.foreground.cwd,
    })

    if r == nil then
      error(err, 0)
    end
  end,
})
