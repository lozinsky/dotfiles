rex.action({
  name = "terminal_browser_split_right",
  title = "Split Terminal Browser Right",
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
          command = { "terminal-browser", "open", "about:blank" },
        },
      }),
    })

    if split == nil then
      error(err, 0)
    end
  end,
})

rex.set("resume.trust.terminal_browser", {
  command = { "/opt/homebrew/bin/terminal-browser", "open", rex.match.name({ prefix = "--restore=" }) },
})
