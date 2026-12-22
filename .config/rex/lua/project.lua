local shell = require("lua.shell")

local M = {}
local HOME_PATH = os.getenv("HOME")
local PROJECTS_PATH = HOME_PATH .. "/Developer"

function M.pick(opts)
  opts = opts or {}

  local projects = {
    {
      id = HOME_PATH .. "/.dotfiles",
      title = "~/.dotfiles",
      icon = "folder",
    },
  }
  local walk = [[
    walk() (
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
    )

    walk "$1"
  ]]

  for p in shell.exec({ "sh", "-c", walk, "sh", PROJECTS_PATH }):gmatch("[^\n]+") do
    table.insert(projects, { id = p, title = p:sub(#PROJECTS_PATH + 2), icon = "folder" })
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

  local project_session_label = (opts.root or opts.cwd):match("[^/]+$")
  local sessions, err = rex.call("session.list", {})

  if sessions == nil then
    error(err, 0)
  end

  local layout = rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    options = { cwd = opts.cwd, command = opts.argv },
  })

  for _, s in ipairs(sessions.sessions) do
    if s.label == project_session_label then
      local window, err = rex.session.new_window({
        session_id = s.session_id,
        layout = layout,
      })

      if window == nil then
        error(err, 0)
      end

      -- https://discord.com/channels/1546797889009881158/1560295127203717161
      rex.exec({ "sleep", "0.2" })
      rex.client.queue("session.select", {
        session_id = s.session_id,
        window_id = window.window_id,
      })
      return
    end
  end

  local session, err = rex.call("session.create", {
    label = project_session_label,
    initial_windows = {
      { layout = layout },
    },
  })

  if session == nil then
    error(err, 0)
  end

  rex.client.queue("session.select", {
    session_id = session.session_id,
    window_id = session.initial_windows[1].window_id,
  })
end

return M
