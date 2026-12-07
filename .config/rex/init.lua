local EXEC_TIMEOUT = 20
local QUICK_EXIT_MAX_MS = 4294967295
local CLAUDE_WORKTREES = "/.claude/worktrees/"

local repos_root = os.getenv("HOME") .. "/Developer"
local claude_sessions_dir = os.getenv("HOME") .. "/.claude/sessions"
local claude_projects_dir = os.getenv("HOME") .. "/.claude/projects"
local login_shell_path = assert(rex.exec({ "/bin/zsh", "-lc", 'printf %s "$PATH"' })).stdout
local actions = {}

local function action(opts)
  table.insert(actions, opts)
  rex.action(opts)
end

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
    rex.client.queue("session.select", { session_id = opts.session_id, window_id = w.window_id })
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

  for repo in exec({ "sh", "-c", walk, "sh", repos_root }):gmatch("[^\n]+") do
    table.insert(repos, repo)
  end

  table.sort(repos, function(a, b)
    return a:lower() < b:lower()
  end)

  return repos
end

local function checkout_label(path)
  local claude_worktree = path:find(CLAUDE_WORKTREES, 1, true)

  if claude_worktree then
    return path:sub(claude_worktree + #CLAUDE_WORKTREES)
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

local function session_create(label, options)
  local session, err = rex.call("session.create", {
    label = label,
    initial_windows = {
      {
        layout = rex.layout.block({
          flavor = "com.superlogical.terminal.shell",
          options = options,
        }),
      },
    },
  })

  if session == nil then
    error(err, 0)
  end

  rex.client.queue("session.select", { session_id = session.session_id })
end

local function claude_session_items(main, checkouts)
  local function project(path)
    return (path:gsub("[^%w]", "-"))
  end

  local titles = {}
  local globs = table.concat({
    project(main) .. "/*.jsonl",
    project(main .. CLAUDE_WORKTREES) .. "*/*.jsonl",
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

local function repo_session_open(ctx, repo)
  local checkouts = {}

  for _, worktree in ipairs(worktree_items(repo)) do
    table.insert(checkouts, worktree.id)
  end

  local sessions = claude_session_items(repo, checkouts)
  local items = {
    { id = ":new", title = "New Session", icon = "plus" },
    { id = ":main", title = "New Session in Main Checkout", icon = "plus" },
  }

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

  local cwd, command = repo, { "claude", "--worktree" }

  if session == ":main" then
    command = { "claude" }
  end

  for _, item in ipairs(sessions) do
    if item.id == session and item.checkout then
      cwd, command = item.checkout, { "claude", "--resume", session }
    elseif item.id == session then
      command = { "claude", "--worktree", "--resume", session }
    end
  end

  local place = rex.ui.pick({
    title = "Open in",
    items = {
      { id = "new", title = "New Session" },
      { id = "current", title = "Current Session" },
    },
  })

  if place == "new" then
    session_create(checkout_label(repo), {
      cwd = cwd,
      command = command,
    })
  elseif place == "current" then
    exec_in_new_window(command, {
      cwd = cwd,
      label = checkout_label(repo),
      focus = true,
      session_id = ctx.session_id,
    })
  end
end

rex.action({
  name = "actions",
  title = "Actions…",
  run = function(ctx)
    local items, action_by_name = {}, {}

    for _, a in ipairs(actions) do
      table.insert(items, { id = a.name, title = a.title })
      action_by_name[a.name] = a
    end

    local name = rex.ui.pick({
      title = "Actions",
      placeholder = "Filter actions",
      items = items,
    })

    if name then
      return action_by_name[name].run(ctx, {})
    end
  end,
})

action({
  name = "zed_open",
  title = "Open Zed",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)
    local ok, root = pcall(exec, { "git", "rev-parse", "--show-toplevel" }, {
      cwd = cwd,
    })

    exec({ "zed", ok and root or cwd })
  end,
})

action({
  name = "editor_open",
  title = "Open Editor",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)
    local ok, root = pcall(exec, { "git", "rev-parse", "--show-toplevel" }, {
      cwd = cwd,
    })

    local split, err = rex.call("session.new_split", {
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = { cwd = ok and root or cwd, command = { "nvim" } },
      }),
    })

    if split == nil then
      error(err, 0)
    end
  end,
})

action({
  name = "changes_open",
  title = "Open Changes",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)
    local ok, root = pcall(exec, { "git", "rev-parse", "--show-toplevel" }, {
      cwd = cwd,
    })

    local split, err = rex.call("session.new_split", {
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = { cwd = ok and root or cwd, command = { "lazygit" } },
      }),
    })

    if split == nil then
      error(err, 0)
    end
  end,
})

action({
  name = "smerge_open",
  title = "Open Sublime Merge",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)

    exec({ "smerge", cwd })
  end,
})

action({
  name = "browser_open",
  title = "Open Browser",
  run = function(ctx)
    local ok, err = rex.call("session.new_split", {
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "terminal-browser", "open", "about:blank" } },
      }),
    })

    if ok == nil then
      error(err, 0)
    end
  end,
})

action({
  name = "claude_open",
  title = "Open Claude",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)

    exec_in_new_window({ "claude" }, { cwd = cwd, label = "Claude", focus = true, session_id = ctx.session_id })
  end,
})

action({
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

    local split, err = rex.call("session.new_split", {
      session_id = ctx.session_id,
      anchor_id = ctx.block_id,
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        options = { cwd = fg.cwd, command = { "claude", "--resume", info.sessionId, "--fork-session" } },
      }),
    })

    if split == nil then
      error(err, 0)
    end
  end,
})

action({
  name = "repo_open",
  title = "Open Repository…",
  run = function(ctx)
    local items = {}

    for _, repo in ipairs(find_outermost_repos()) do
      table.insert(items, { id = repo, title = repo:sub(#repos_root + 2), icon = "folder" })
    end

    local repo = rex.ui.pick({
      title = "Open repository",
      placeholder = "Filter repositories",
      items = items,
    })

    if repo then
      repo_session_open(ctx, repo)
    end
  end,
})

action({
  name = "dotfiles_open",
  title = "Open Dotfiles",
  run = function(ctx)
    repo_session_open(ctx, os.getenv("HOME") .. "/.dotfiles")
  end,
})

action({
  name = "repo_create",
  title = "Create Repository…",
  run = function()
    local name = rex.ui.input({
      title = "Create repository",
      placeholder = "Repository name",
    })

    name = name and name:match("^%s*(.-)%s*$")

    if name == nil or name == "" then
      return
    end

    local repo = repos_root .. "/" .. name

    exec({ "mkdir", repo })
    exec({ "git", "init", "--quiet" }, { cwd = repo })

    session_create(name, { cwd = repo, command = { "claude" } })
  end,
})

action({
  name = "worktree_remove",
  title = "Remove Worktree…",
  run = function(ctx)
    local cwd = process_foreground_cwd(ctx)
    local worktrees = worktree_items(cwd)
    local repo = table.remove(worktrees, 1).id

    if #worktrees == 0 then
      error("no worktrees besides the main checkout", 0)
    end

    local path = rex.ui.pick({
      title = "Remove worktree",
      placeholder = "Filter worktrees",
      items = worktrees,
    })

    if path == nil then
      return
    end

    local force = ""
    local branch = exec({ "git", "branch", "--show-current" }, { cwd = path })
    local losses = {}

    if branch ~= "" then
      local unpushed = tonumber(exec({ "git", "rev-list", "--count", branch, "--not", "--remotes" }, { cwd = path }))

      if unpushed > 0 then
        table.insert(losses, unpushed .. " commit(s) not on any remote")
      end
    end

    if exec({ "git", "status", "--porcelain" }, { cwd = path }) ~= "" then
      table.insert(losses, "uncommitted changes")
    end

    if #losses > 0 then
      local answer = rex.ui.pick({
        title = checkout_label(path) .. " has " .. table.concat(losses, " and "),
        items = {
          { id = "delete", title = "Delete anyway" },
          { id = "cancel", title = "Cancel" },
        },
      })

      if answer ~= "delete" then
        return
      end

      force = "--force "
    end

    local view, err = rex.call("session.view", { session_id = ctx.session_id })

    if view == nil then
      error(err, 0)
    end

    local windows_to_close = {}

    for _, window in ipairs(view.windows or {}) do
      for _, layer in ipairs(window.layers or {}) do
        for _, block in ipairs(layer.blocks or {}) do
          local p =
            rex.call("block.method", { session_id = ctx.session_id, block_id = block.block_id, method = "process" })
          local block_cwd = p and p.foreground and p.foreground.cwd

          if block_cwd and (block_cwd == path or block_cwd:sub(1, #path + 1) == path .. "/") then
            windows_to_close[window.window_id] = true
          end
        end
      end
    end

    local remove = 'git worktree unlock "$1" 2>/dev/null; git worktree remove '
      .. force
      .. '"$1" && { [ -z "$2" ] || git branch -D "$2"; } && rex block close "$REX_BLOCK"'

    exec_in_new_window({ "sh", "-c", remove, "sh", path, branch }, {
      cwd = repo,
      label = "Remove " .. checkout_label(path),
      keep_open = true,
    })

    for window_id in pairs(windows_to_close) do
      rex.call("session.close_window", { session_id = ctx.session_id, window_id = window_id })
    end
  end,
})

rex.exec({ "sh", "-c", 'pkill -f "^caffeinate -di -w $PPID$"; caffeinate -di -w "$PPID" >/dev/null 2>&1 &' })

rex.bind("shift+cmd+r", "actions")
