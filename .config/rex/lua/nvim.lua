local project = require("lua.project")

rex.action({
  name = "nvim_open",
  title = "Open Nvim...",
  run = function()
    project.open({
      cwd = project.pick({ title = "Open Nvim" }),
      argv = { "nvim" },
    })
  end,
})

rex.action({
  name = "nvim_split_right",
  title = "Split Nvim Right",
  run = function(ctx)
    local process = assert(rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    }))

    assert(rex.session.new_split({
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = {
          cwd = process.foreground.cwd,
          command = { "nvim" },
        },
      }),
    }))
  end,
})

rex.bind("alt+cmd+e", "nvim_split_right")

rex.set("resume.trust.nvim", { command = { "nvim" }, detect = true })
