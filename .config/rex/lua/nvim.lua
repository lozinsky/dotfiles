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
    local process = rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    })
    local split, err = rex.session.new_split({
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
    })

    if split == nil then
      error(err, 0)
    end
  end,
})

rex.bind("alt+cmd+e", "nvim_split_right")

rex.set("resume.trust.nvim", { command = { "nvim" }, detect = true })
