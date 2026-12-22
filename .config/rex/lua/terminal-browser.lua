rex.action({
  name = "terminal_browser_split_right",
  title = "Split Terminal Browser Right",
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
          command = { "terminal-browser", "open", "about:blank" },
        },
      }),
    }))
  end,
})

rex.set("resume.trust.terminal_browser", {
  command = { "/opt/homebrew/bin/terminal-browser", "open", rex.match.name({ prefix = "--restore=" }) },
})
