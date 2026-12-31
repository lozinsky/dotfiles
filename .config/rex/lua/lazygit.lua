local project = require("lua.project")

rex.action({
  name = "lazygit_open",
  title = "Open Lazygit",
  run = function(ctx)
    assert(rex.session.new_layer({
      window_id = ctx.window_id,
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = {
          cwd = project.root(),
          command = { "lazygit" },
        },
      }),
    }))
  end,
})

rex.bind("alt+cmd+g", "lazygit_open")

rex.set("resume.trust.lazygit", { command = { "lazygit" }, detect = true })
