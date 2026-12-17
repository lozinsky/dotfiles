local EXEC_TIMEOUT = 20
local QUICK_EXIT_MAX_MS = 4294967295
local CLAUDE_WORKTREES_DIR = "/.claude/worktrees/"

local repos_dir = os.getenv("HOME") .. "/Developer"
local claude_sessions_dir = os.getenv("HOME") .. "/.claude/sessions"
local claude_projects_dir = os.getenv("HOME") .. "/.claude/projects"
local login_shell_path = assert(rex.exec({ "/bin/zsh", "-lc", 'printf %s "$PATH"' })).stdout

local function exec(argv, opts)
  opts = opts or {}

  local r, err = rex.exec(argv, {
    cwd = opts.cwd,
    timeout = EXEC_TIMEOUT,
    env = { PATH = login_shell_path },
  })

  if r == nil then
    error(err, 0)
  end

  if not r.ok then
    error(r.timed_out and argv[1] .. " timed out" or r.stderr ~= "" and r.stderr or r.stdout, 0)
  end

  return (r.stdout:gsub("\n+$", ""))
end

-- https://discord.com/channels/1546797889009881158/1560295127203717161
local function select_in_app(args)
  rex.exec({ "sleep", "0.2" })
  rex.client.queue("session.select", args)
end

local function exec_in_new_window(argv, opts)
  opts = opts or {}

  local w, err = rex.session.new_window({
    window_label = opts.label,
    focus = false,
    layout = rex.layout.block({
      flavor = "com.superlogical.terminal.shell",
      options = {
        cwd = opts.cwd,
        command = argv,
        exit = opts.keep_open and { on_completion = false } or opts.keep_open_on_failure and {
          quick_exit_threshold_ms = QUICK_EXIT_MAX_MS,
        } or nil,
      },
    }),
  })

  if w == nil then
    error(err, 0)
  end

  if opts.focus then
    select_in_app({ session_id = opts.session_id, window_id = w.window_id })
  end

  return w
end

local function process_foreground(ctx)
  local p = rex.block.call("com.superlogical.terminal", "process", {
    block_id = ctx.block_id,
  })

  return p and p.foreground
end

local function process_foreground_cwd(ctx)
  local fg = process_foreground(ctx)
  local cwd = fg and fg.cwd

  if cwd == nil then
    error("can't tell the focused pane's directory", 0)
  end

  return cwd
end

local function repo_root(ctx)
  local cwd = process_foreground_cwd(ctx)
  local ok, root = pcall(exec, { "git", "rev-parse", "--show-toplevel" }, { cwd = cwd })

  return ok and root or cwd
end

local function split_open(ctx, options)
  local split, err = rex.call("session.new_split", {
    session_id = ctx.session_id,
    anchor_id = ctx.block_id,
    direction = "horizontal",
    side = "after",
    focus = true,
    layout = rex.layout.block({
      flavor = "com.superlogical.terminal.shell",
      options = options,
    }),
  })

  if split == nil then
    error(err, 0)
  end
end

local function find_outermost_repos()
  local repos = {}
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

  for repo in exec({ "sh", "-c", walk, "sh", repos_dir }):gmatch("[^\n]+") do
    table.insert(repos, repo)
  end

  table.sort(repos, function(a, b)
    return a:lower() < b:lower()
  end)

  return repos
end

local function checkout_label(path)
  local claude_worktree = path:find(CLAUDE_WORKTREES_DIR, 1, true)

  if claude_worktree then
    return path:sub(claude_worktree + #CLAUDE_WORKTREES_DIR)
  end

  return path:match("[^/]+$")
end

local function worktree_items(repo)
  local items = {}
  local worktrees = exec({ "git", "worktree", "list", "--porcelain" }, { cwd = repo })

  for line in worktrees:gmatch("[^\n]+") do
    local path = line:match("^worktree (.+)")

    if path then
      table.insert(items, {
        id = path,
        title = checkout_label(path),
        subtitle = path,
        detail = "detached",
        icon = "branch",
      })
    elseif line:match("^branch ") then
      items[#items].detail = line:match("^branch refs/heads/(.+)")
    elseif line:match("^prunable") then
      table.remove(items)
    end
  end

  return items
end

local function claude_name(base)
  local taken = {}
  local names = exec({ "sh", "-c", 'jq -r ".name // empty" "$1"/*.json', "sh", claude_sessions_dir })

  for name in names:gmatch("[^\n]+") do
    taken[name] = true
  end

  local name, n = base, 1

  while taken[name] do
    n = n + 1
    name = base .. "-" .. n
  end

  return name
end

local function session_find(label)
  local listed, err = rex.call("session.list", {})

  if listed == nil then
    error(err, 0)
  end

  for _, session in ipairs(listed.sessions) do
    if session.label == label then
      return session.session_id
    end
  end
end

local function project_window_open(project, options)
  local label = checkout_label(project)
  local layout = rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    options = { cwd = options.cwd, command = options.command },
  })
  local session_id = session_find(label)

  if session_id == nil then
    local session, err = rex.call("session.create", { label = label, initial_windows = { { layout = layout } } })

    if session == nil then
      error(err, 0)
    end

    return select_in_app({ session_id = session.session_id })
  end

  local w, err = rex.call("session.new_window", { session_id = session_id, layout = layout })

  if w == nil then
    error(err, 0)
  end

  select_in_app({ session_id = session_id, window_id = w.window_id })
end

local function claude_session_items(main, checkouts)
  local function project(path)
    return (path:gsub("[^%w]", "-"))
  end

  local titles = {}
  local globs = table.concat({
    project(main) .. "/*.jsonl",
    project(main .. CLAUDE_WORKTREES_DIR) .. "*/*.jsonl",
  }, " ")
  local files = exec({
    "sh",
    "-c",
    'cd "$1" && ls -t -- ' .. globs .. " 2>/dev/null || true",
    "sh",
    claude_projects_dir,
  })
  local entries = exec({
    "sh",
    "-c",
    'cd "$1" && rg -H --no-heading -e "$2" -- ' .. globs .. " 2>/dev/null || true",
    "sh",
    claude_projects_dir,
    '"type":"(custom-title|ai-title|last-prompt)"',
  })

  for file, json in entries:gmatch("([^\n:]+)%.jsonl:([^\n]+)") do
    local entry = rex.json.decode(json) or {}
    local t = titles[file] or {}

    t.custom = entry.customTitle or t.custom
    t.ai = entry.aiTitle or t.ai
    t.prompt = entry.lastPrompt or t.prompt

    titles[file] = t
  end

  local live = {}

  for _, checkout in ipairs(checkouts) do
    live[project(checkout)] = checkout
  end

  local items = {}

  for file in files:gmatch("([^\n]+)%.jsonl") do
    local t = titles[file] or {}
    local title = t.custom or t.ai or t.prompt

    if title then
      local id = file:match("[^/]+$")

      table.insert(items, {
        id = id,
        title = title,
        detail = id:sub(1, 8),
        checkout = live[file:match("^[^/]+")],
      })
    end
  end

  return items
end

local function window_create(ctx, options)
  exec_in_new_window(options.command, {
    cwd = options.cwd,
    focus = true,
    session_id = ctx.session_id,
    keep_open_on_failure = true,
  })
end

local function place_open(repo, command, open, here)
  local places = {
    { id = ":worktree", title = "New Worktree" },
    { id = ":main",     title = "Main Checkout" },
  }

  if here == repo then
    table.insert(places, 1, table.remove(places))
  elseif here then
    table.insert(places, 1, { id = ":here", title = checkout_label(here) })
  end

  local place = rex.ui.pick({ title = "Open in", items = places })

  if place == nil then
    return
  end

  if place == ":worktree" then
    table.insert(command, 2, "--worktree")
  end

  open({ cwd = place == ":here" and here or repo, command = command })
end

local function repo_session_open(repo, open, here)
  local checkouts = {}

  for _, worktree in ipairs(worktree_items(repo)) do
    table.insert(checkouts, worktree.id)
  end

  local sessions = claude_session_items(repo, checkouts)
  local items = { { id = ":new", title = "New Session", icon = "plus" } }

  for _, item in ipairs(sessions) do
    table.insert(items, item)
  end

  local session = rex.ui.pick({
    title = checkout_label(repo),
    placeholder = "Filter sessions",
    items = items,
  })

  if session == nil then
    return
  end

  local checkout

  for _, item in ipairs(sessions) do
    if item.id == session then
      checkout = item.checkout
    end
  end

  local command = session == ":new" and { "claude" } or { "claude", "--resume", session }

  if checkout and checkout ~= repo then
    return open({ cwd = checkout, command = command })
  end

  place_open(repo, command, open, checkout == repo and repo or here)
end

local function project_open(project)
  repo_session_open(project, function(options)
    project_window_open(project, options)
  end)
end

local function project_pick()
  local items = {}

  for _, repo in ipairs(find_outermost_repos()) do
    table.insert(items, { id = repo, title = repo:sub(#repos_dir + 2), icon = "folder" })
  end

  return rex.ui.pick({
    title = "Open project",
    placeholder = "Filter projects",
    items = items,
  })
end

rex.action({
  name = "zed_open",
  title = "Open Zed",
  run = function(ctx)
    exec({ "zed", repo_root(ctx) })
  end,
})

rex.action({
  name = "smerge_open",
  title = "Open Sublime Merge",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)

    exec({ "smerge", cwd })
  end,
})

rex.action({
  name = "neovim_open",
  title = "Open Neovim",
  run = function(ctx)
    split_open(ctx, { cwd = repo_root(ctx), command = { "nvim" } })
  end,
})

rex.action({
  name = "lazygit_open",
  title = "Open Lazygit",
  run = function(ctx)
    split_open(ctx, { cwd = repo_root(ctx), command = { "lazygit" } })
  end,
})

rex.action({
  name = "browser_open",
  title = "Open Browser",
  run = function(ctx)
    split_open(ctx, { command = { "terminal-browser", "open", "about:blank" } })
  end,
})

rex.action({
  name = "claude_fork",
  title = "Fork Claude",
  run = function(ctx)
    local fg = process_foreground(ctx)

    if fg == nil or fg.name ~= "claude" then
      error("the focused pane isn't running claude", 0)
    end

    local info = rex.json.decode(exec({ "cat", claude_sessions_dir .. "/" .. fg.pid .. ".json" })) or {}

    if info.sessionId == nil then
      error("can't find the claude session id", 0)
    end

    local session_id = info.sessionId
    local transcript = exec({
      "sh",
      "-c",
      'ls -- "$1"/*/"$2".jsonl 2>/dev/null || true',
      "sh",
      claude_projects_dir,
      session_id,
    })

    if transcript == "" then
      session_id = exec({ "ps", "-o", "command=", "-p", tostring(fg.pid) }):match("%-%-resume (%S+)")

      if session_id == nil then
        error("the claude session has no messages to fork yet", 0)
      end
    end

    local name = claude_name((info.name or checkout_label(fg.cwd)):gsub("%-fork%-?%d*$", "") .. "-fork")
    local command = { "claude", "--resume", session_id, "--fork-session", "--name", name }
    local ok, worktrees = pcall(worktree_items, fg.cwd)

    if not ok then
      return window_create(ctx, { cwd = fg.cwd, command = command })
    end

    place_open(worktrees[1].id, command, function(options)
      window_create(ctx, options)
    end, exec({ "git", "rev-parse", "--show-toplevel" }, { cwd = fg.cwd }))
  end,
})

rex.action({
  name = "claude_open",
  title = "Open Claude",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)
    local ok, worktrees = pcall(worktree_items, cwd)

    if not ok then
      return window_create(ctx, { cwd = cwd, command = { "claude" } })
    end

    repo_session_open(worktrees[1].id, function(options)
      window_create(ctx, options)
    end, repo_root(ctx))
  end,
})

rex.action({
  name = "project_open",
  title = "Open Project…",
  run = function()
    local project = project_pick()

    if project then
      project_open(project)
    end
  end,
})

rex.action({
  name = "dotfiles_open",
  title = "Open Dotfiles…",
  run = function()
    project_open(os.getenv("HOME") .. "/.dotfiles")
  end,
})

rex.action({
  name = "project_create",
  title = "Create Project…",
  run = function()
    local name = rex.ui.input({
      title = "Create project",
      placeholder = "Project name",
    })

    name = name and name:match("^%s*(.-)%s*$")

    if name == nil or name == "" then
      return
    end

    local project = repos_dir .. "/" .. name

    exec({ "mkdir", project })
    exec({ "git", "init", "--quiet" }, { cwd = project })

    project_window_open(project, { cwd = project, command = { "claude" } })
  end,
})

rex.set("resume.trust.terminal_browser", {
  command = { "/opt/homebrew/bin/terminal-browser", "open", rex.match.name({ prefix = "--restore=" }) },
})

rex.set("resume.trust.nvim", {
  command = { "nvim" },
  detect = true,
})

rex.set("resume.trust.lazygit", {
  command = { "lazygit" },
  detect = true,
})

rex.exec({ "sh", "-c", 'pkill -f "^caffeinate -di -w $PPID$"; caffeinate -di -w "$PPID" >/dev/null 2>&1 &' })

rex.bind("alt+cmd+e", "neovim_open")
rex.bind("alt+cmd+g", "lazygit_open")
rex.bind("alt+cmd+p", "project_open")
rex.bind("alt+cmd+a", "claude_open")
