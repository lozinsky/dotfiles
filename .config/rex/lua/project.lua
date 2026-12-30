local shell = require("lua.shell")

local M = {}
local HOME_PATH = os.getenv("HOME")
local PROJECTS_PATH = HOME_PATH .. "/Developer"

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

function M.root(ctx)
  local process = assert(rex.block.call("com.superlogical.terminal", "process", {
    block_id = ctx.block_id,
  }))
  local foreground = assert(process.foreground, "No foreground process in the focused pane")
  local root = M.worktree(foreground.cwd)

  return root
end

function M.display_path(path)
  if path == HOME_PATH or path:sub(1, #HOME_PATH + 1) == HOME_PATH .. "/" then
    return "~" .. path:sub(#HOME_PATH + 1)
  end

  return path
end

function M.pick(opts)
  opts = opts or {}

  local projects = { project_item(HOME_PATH .. "/.dotfiles") }
  local walk = [[
    walk() {
      for d in "$1"/*/; do
        d=${d%/}

        if [ ! -d "$d" ] || [ -L "$d" ] || [ "${d##*/}" = node_modules ]; then
          continue
        elif [ -e "$d/.git" ]; then
          echo "$d"
        else
          walk "$d"
        fi
      done
    }

    walk "$1"
  ]]

  for p in shell.exec({ "sh", "-c", walk, "sh", PROJECTS_PATH }):gmatch("[^\n]+") do
    table.insert(projects, project_item(p))
  end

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
  local sessions = assert(rex.call("session.list", {}))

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
      rex.exec({ "sleep", "0.2" })
      rex.client.queue("session.select", {
        session_id = s.session_id,
        window_id = window.window_id,
      })
      return
    end
  end

  local session = assert(rex.call("session.create", {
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
