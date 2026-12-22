local agent = require("lua.agent")
local project = require("lua.project")
local shell = require("lua.shell")

local HOME_PATH = os.getenv("HOME")
local CODEX_PATH = HOME_PATH .. "/.codex"

local function open(cwd)
  agent.open({
    cwd = cwd,
    worktree_current = function(main)
      project.open({
        cwd = cwd,
        argv = { "codex" },
        root = main,
      })
    end,
    worktree_new = function()
      project.open({
        cwd = cwd,
        argv = { "codex", "--worktree" },
      })
    end,
  })
end

local function resume(cwd, session_id)
  agent.open({
    cwd = cwd,
    worktree_current = function(main)
      project.open({
        cwd = cwd,
        argv = { "codex", "resume", session_id, "-C", cwd },
        root = main,
      })
    end,
    worktree_new = function()
      project.open({
        cwd = cwd,
        argv = { "codex", "fork", session_id, "-C", cwd, "--worktree" },
      })
    end,
  })
end

local function fork(cwd, session_id)
  agent.open({
    cwd = cwd,
    fork = true,
    worktree_current = function(main)
      project.open({
        cwd = cwd,
        argv = { "codex", "fork", session_id, "-C", cwd },
        root = main,
      })
    end,
    worktree_new = function(main)
      local path = main or cwd

      project.open({
        cwd = path,
        argv = { "codex", "fork", session_id, "-C", path, "--worktree" },
      })
    end,
  })
end

rex.action({
  name = "codex_open",
  title = "Open Codex...",
  run = function()
    open(project.pick({ title = "Open Codex" }))
  end,
})

rex.action({
  name = "codex_split_right",
  title = "Split Codex Right",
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
          command = { "codex" },
        },
      }),
    })

    if split == nil then
      error(err, 0)
    end
  end,
})

rex.action({
  name = "codex_fork",
  title = "Fork Codex...",
  run = function(ctx)
    local cwd, session_id = agent.current_session(ctx, {
      program = "codex",
      get_session_id = function(command)
        for i, arg in ipairs(command) do
          if arg == "resume" then
            local id = command[i + 1]

            if id and id:match("^%x+%-%x+%-%x+%-%x+%-%x+$") then
              return id
            end
          end
        end
      end,
    })

    fork(cwd, session_id)
  end,
})

rex.action({
  name = "codex_resume",
  title = "Resume Codex...",
  run = function()
    local session = agent.pick_session({
      title = "Resume Codex",
      load = function(ctx)
        local query = [[
          import { Database } from "bun:sqlite"
          import { existsSync, statSync } from "node:fs"

          const [, home, limit, offset] = Bun.argv
          const db = new Database(home + "/state_5.sqlite", { readonly: true })
          const worktrees = home + "/worktrees/"
          const roots = db.query(`
            SELECT DISTINCT cwd FROM threads
            WHERE git_origin_url = ? AND cwd NOT LIKE ?
          `)
          const sessions = db.query(`
            SELECT id, cwd, git_origin_url,
                   CASE WHEN archived THEN 'Archived · ' ELSE '' END || substr(id, 1, 8) AS detail,
                   coalesce(nullif(name, ''), nullif(substr(title, 1, 120), ''), id) AS title
            FROM threads
            ORDER BY updated_at DESC, id
            LIMIT ? OFFSET ?
          `).all(Number(limit), Number(offset))

          function checkout(cwd, origin) {
            if (!origin || !cwd.startsWith(worktrees) || existsSync(cwd + "/.git")) return cwd

            const matches = roots.all(origin, worktrees + "%").filter(({ cwd }) =>
              statSync(cwd + "/.git", { throwIfNoEntry: false })?.isDirectory()
            )

            return matches.length === 1 ? matches[0].cwd : cwd
          }

          const items = sessions.map(({ cwd, git_origin_url, ...item }) => ({
            ...item,
            subtitle: checkout(cwd, git_origin_url),
          }))

          console.log(JSON.stringify(items))
        ]]
        local result = shell.exec({
          "bun",
          "-e",
          query,
          CODEX_PATH,
          tostring(ctx.limit),
          tostring(ctx.offset),
        })

        return assert(rex.json.decode(result))
      end,
    })

    if session then
      resume(session.subtitle, session.id)
    end
  end,
})
