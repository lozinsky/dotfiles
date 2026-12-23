local agent = require("lua.agent")

rex.action({
  name = "hunk_split_right",
  title = "Split Hunk Right",
  run = function(ctx)
    local process = assert(rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    }))
    local fg = assert(process.foreground, "No foreground process in the focused pane")

    if not agent.is_agent(fg.name) then
      error("Run Split Hunk Right from an agent pane", 0)
    end

    assert(rex.session.new_split({
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = {
          cwd = fg.cwd,
          command = { "hunk", "diff", "HEAD", "--watch" },
          env = {
            HUNK_CALLBACK_BLOCK = ctx.block_id,
            HUNK_CALLBACK_PID = fg.pid,
            HUNK_CALLBACK_PROGRAM = fg.name,
          },
        },
      }),
    }))
  end,
})

rex.bind("alt+cmd+h", "hunk_split_right")
