local shell = require("lua.shell")

local M = {}
local RESUME_SESSIONS_LIMIT = 2000

function M.pick_session(opts)
  local offset = 0

  while true do
    local sessions = opts.load({ limit = RESUME_SESSIONS_LIMIT, offset = offset })

    if #sessions == RESUME_SESSIONS_LIMIT then
      sessions[RESUME_SESSIONS_LIMIT] = { id = ":more", title = "Older sessions..." }
    end

    local id = rex.ui.pick({
      title = opts.title,
      placeholder = "Filter sessions...",
      items = sessions,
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

function M.open(opts)
  if opts.cwd == nil then
    return
  end

  local ok, dirs = pcall(shell.exec, {
    "git",
    "rev-parse",
    "--path-format=absolute",
    "--git-dir",
    "--git-common-dir",
  }, { cwd = opts.cwd })

  if ok then
    local git_dir, common_dir = dirs:match("^(.-)\n(.+)$")

    if git_dir ~= common_dir then
      local worktrees = shell.exec({ "git", "worktree", "list", "--porcelain", "-z" }, { cwd = opts.cwd })
      local main = assert(worktrees:match("^worktree ([^%z]+)"))

      return opts.worktree_current(main)
    end
  end

  local worktree = rex.ui.pick({
    title = "Open in",
    items = {
      { id = ":current", title = "Use current Git worktree", subtitle = opts.cwd },
      { id = ":new", title = "Create new Git worktree" },
    },
  })

  if worktree == ":current" then
    opts.worktree_current()
  elseif worktree == ":new" then
    opts.worktree_new()
  end
end

return M
