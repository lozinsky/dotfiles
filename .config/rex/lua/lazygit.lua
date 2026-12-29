rex.action({
  name = "lazygit_open",
  title = "Open Lazygit",
  run = function(ctx)
    local process = assert(rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    }))

    assert(rex.session.new_layer({
      session_id = ctx.session_id,
      window_id = ctx.window_id,
      bounds = { 0.05, 0.05, 0.9, 0.9 },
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

rex.bind("alt+cmd+g", "lazygit_open")

rex.set("resume.trust.lazygit", { command = { "lazygit" }, detect = true })
