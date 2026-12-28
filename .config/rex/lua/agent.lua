local project = require("lua.project")
local shell = require("lua.shell")

local M = {}
local RESUME_SESSIONS_LIMIT = 2000
local programs = {}

function M.register(program)
  programs[program] = true
end

function M.is_agent(program)
  return programs[program] == true
end

function M.pick_session(opts)
  local offset = 0

  while true do
    local sessions = opts.load({ limit = RESUME_SESSIONS_LIMIT, offset = offset })
    local items = {}

    for i, s in ipairs(sessions) do
      items[i] = {
        id = s.id,
        title = s.title,
        subtitle = project.display_path(s.cwd),
        detail = s.detail,
      }
    end

    if #items == RESUME_SESSIONS_LIMIT then
      items[RESUME_SESSIONS_LIMIT] = { id = ":more", title = "Older sessions..." }
    end

    local id = rex.ui.pick({
      title = opts.title,
      placeholder = "Filter sessions...",
      items = items,
    })

    if id == nil then
      return
    end

    if id == ":more" then
      offset = offset + RESUME_SESSIONS_LIMIT - 1
    else
      for _, s in ipairs(sessions) do
        if s.id == id then
          return s
        end
      end
    end
  end
end

function M.current_session(ctx, opts)
  local program = opts.program
  local args = { block_id = ctx.block_id }
  local process = assert(rex.block.call("com.superlogical.terminal", "process", args))
  local fg = process.foreground

  if fg == nil or fg.name ~= program then
    error("The focused pane isn't running " .. program, 0)
  end

  local resume = assert(rex.block.call("com.superlogical.terminal", "program_resume_records", args))

  for _, record in ipairs(resume.records) do
    if record.program == program and record.owner.pid == fg.pid and record.owner.name == fg.name then
      local id = opts.get_session_id(record.reported_command or record.command)

      if id then
        return record.cwd or fg.cwd, id
      end
    end
  end

  error("No " .. program .. " session to fork in the focused pane", 0)
end

function M.open(opts)
  if opts.cwd == nil then
    return
  end

  local worktree = opts.cwd
  local main_worktree = opts.cwd
  local ok, dirs = pcall(shell.exec, {
    "git",
    "rev-parse",
    "--path-format=absolute",
    "--show-toplevel",
    "--git-dir",
    "--git-common-dir",
  }, { cwd = opts.cwd })

  if ok then
    local toplevel, git_dir, common_dir = dirs:match("^(.-)\n(.-)\n(.+)$")

    worktree = toplevel
    main_worktree = toplevel

    if git_dir ~= common_dir then
      local worktrees = shell.exec({ "git", "worktree", "list", "--porcelain", "-z" }, { cwd = worktree })

      main_worktree = assert(worktrees:match("^worktree ([^%z]+)"))
    end
  end

  local target = ":current"

  if opts.fork or worktree == main_worktree then
    target = rex.ui.pick({
      title = "Open in",
      items = {
        { id = ":current", title = "Use current Git worktree", subtitle = worktree },
        { id = ":new", title = "Create new Git worktree" },
      },
    })
  end

  if target == ":current" then
    project.open({ cwd = worktree, main_worktree = main_worktree, argv = opts.argv })
  elseif target == ":new" then
    project.open({ cwd = main_worktree, argv = opts.worktree_argv })
  end
end

return M
