local shell = require("lua.shell")

local M = {}
local HOME_DIR = rex.fs.home_dir()
local PROJECTS_DIR = HOME_DIR .. "/Developer"

local function project_item(path)
  return {
    id = path,
    title = path:match("[^/]+$"),
    subtitle = M.display_path(path),
    icon = "folder",
  }
end

function M.worktree(cwd)
  local ok, dirs = pcall(shell.exec, {
    "git",
    "rev-parse",
    "--path-format=absolute",
    "--show-toplevel",
    "--git-dir",
    "--git-common-dir",
  }, { cwd = cwd })

  if not ok then
    return cwd, false
  end

  local root, git_dir, git_common_dir = dirs:match("^(.-)\n(.-)\n(.+)$")

  return root or cwd, git_dir ~= git_common_dir
end

function M.root()
  local process = assert(rex.block.call("com.superlogical.terminal", "process"))
  local foreground = assert(process.foreground, "No foreground process in the focused pane")
  local root = M.worktree(foreground.cwd)

  return root
end

function M.display_path(path)
  if path == HOME_DIR or path:sub(1, #HOME_DIR + 1) == HOME_DIR .. "/" then
    return "~" .. path:sub(#HOME_DIR + 1)
  end

  return path
end

function M.pick(opts)
  opts = opts or {}

  local projects = { project_item(HOME_DIR .. "/.dotfiles") }

  local function walk(dir)
    for _, entry in ipairs(rex.fs.list(dir) or {}) do
      local name = entry.name

      if entry.kind == "directory" and not entry.link and name ~= "node_modules" and name:sub(1, 1) ~= "." then
        local path = dir .. "/" .. name

        if rex.fs.exists(path .. "/.git") then
          table.insert(projects, project_item(path))
        else
          walk(path)
        end
      end
    end
  end

  walk(PROJECTS_DIR)

  table.sort(projects, function(a, b)
    return a.id:lower() < b.id:lower()
  end)

  return rex.ui.pick({
    title = opts.title,
    placeholder = "Filter projects...",
    items = projects,
  })
end

function M.open(opts)
  if opts.cwd == nil then
    return
  end

  local project_session_label = (opts.main_worktree or opts.cwd):match("[^/]+$")
  local sessions = assert(rex.session.list({}))

  local layout = rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    options = { cwd = opts.cwd, command = opts.argv },
  })

  for _, s in ipairs(sessions.sessions) do
    if s.label == project_session_label then
      local window = assert(rex.session.new_window({
        session_id = s.session_id,
        layout = layout,
      }))

      -- https://discord.com/channels/1546797889009881158/1560295127203717161
      rex.sleep(0.2)
      rex.client.queue("session.select", {
        session_id = s.session_id,
        window_id = window.window_id,
      })
      return
    end
  end

  local session = assert(rex.session.create({
    label = project_session_label,
    initial_windows = {
      { layout = layout },
    },
  }))

  rex.client.queue("session.select", {
    session_id = session.session_id,
    window_id = session.initial_windows[1].window_id,
  })
end

return M
