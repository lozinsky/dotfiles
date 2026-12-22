rex.action({
  name = "lazygit_split_right",
  title = "Split Lazygit Right",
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
          command = { "lazygit" },
        },
      }),
    }))
  end,
})

rex.bind("alt+cmd+g", "lazygit_split_right")

rex.set("resume.trust.lazygit", { command = { "lazygit" }, detect = true })
