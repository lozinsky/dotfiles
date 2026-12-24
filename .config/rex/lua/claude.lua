local agent = require("lua.agent")
local project = require("lua.project")
local shell = require("lua.shell")

local HOME_PATH = os.getenv("HOME")
local CLAUDE_PATH = HOME_PATH .. "/.claude"

local function open(cwd)
  agent.open({
    cwd = cwd,
    worktree_current = function(main)
      project.open({
        cwd = cwd,
        argv = { "claude" },
        root = main,
      })
    end,
    worktree_new = function()
      project.open({
        cwd = cwd,
        argv = { "claude", "-w" },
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
        argv = { "claude", "-r", session_id },
        root = main,
      })
    end,
    worktree_new = function()
      project.open({
        cwd = cwd,
        argv = { "claude", "-r", session_id, "-w" },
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
        argv = { "claude", "-r", session_id, "--fork-session" },
        root = main,
      })
    end,
    worktree_new = function(main)
      project.open({
        cwd = main or cwd,
        argv = { "claude", "-r", session_id, "--fork-session", "-w" },
      })
    end,
  })
end

agent.register("claude")

rex.action({
  name = "claude_open",
  title = "Open Claude...",
  run = function()
    open(project.pick({ title = "Open Claude" }))
  end,
})

rex.action({
  name = "claude_split_right",
  title = "Split Claude Right",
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
          command = { "claude" },
        },
      }),
    }))
  end,
})

rex.action({
  name = "claude_fork",
  title = "Fork Claude...",
  run = function(ctx)
    local cwd, session_id = agent.current_session(ctx, {
      program = "claude",
      get_session_id = function(command)
        for i, arg in ipairs(command) do
          if arg == "--resume" or arg == "-r" then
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
  name = "claude_resume",
  title = "Resume Claude...",
  run = function()
    local session = agent.pick_session({
      title = "Resume Claude",
      load = function(ctx)
        local query = [[
          import { existsSync } from "node:fs"
          import { basename } from "node:path"

          const [, cwd, limit, offset] = Bun.argv
          const glob = new Bun.Glob("projects/*/*.jsonl")
          const files = Array.from(
            glob.scanSync({ cwd, absolute: true }),
            path => Bun.file(path)
          )

          files.sort((a, b) => b.lastModified - a.lastModified)

          function lastEntry(data, needle, accept) {
            for (let at = data.lastIndexOf(needle); at !== -1; ) {
              const start = data.lastIndexOf(10, at) + 1
              const end = data.indexOf(10, at)

              try {
                const entry = JSON.parse(data.toString("utf8", start, end === -1 ? data.length : end))

                if (accept(entry)) return { entry, start }
              } catch {}

              at = start > 0 ? data.lastIndexOf(needle, start - 1) : -1
            }
          }

          function lastValue(data, key) {
            return lastEntry(data, `"${key}":`, entry => entry?.[key])
          }

          function lastWorktree(data) {
            return lastEntry(data, '"type":"worktree-state"', entry => entry?.type === "worktree-state")
          }

          const sessions = []
          let skip = Number(offset)

          for (const file of files) {
            const data = Buffer.from(await file.arrayBuffer())
            const state = lastWorktree(data)
            const worktree = state?.entry.worktreeSession
            const last = lastValue(data, "cwd")
            let path = last?.entry.cwd

            if (state && !(last?.start >= state.start)) {
              const previous = worktree ?? lastWorktree(data.subarray(0, state.start))?.entry.worktreeSession
              path = previous?.originalCwd ?? path
            }

            if (!path) continue
            if (skip > 0) {
              skip--
              continue
            }

            const id = basename(file.name, ".jsonl")
            const title =
              lastValue(data, "customTitle")?.entry.customTitle ||
              lastValue(data, "aiTitle")?.entry.aiTitle ||
              lastValue(data, "lastPrompt")?.entry.lastPrompt ||
              id

            if (worktree?.worktreePath) {
              path = existsSync(worktree.worktreePath + "/.git") ? worktree.worktreePath : worktree.originalCwd ?? path
            }

            sessions.push({
              id,
              title: Array.from(title).slice(0, 120).join(""),
              subtitle: path,
              detail: id.slice(0, 8),
            })

            if (sessions.length === Number(limit)) break
          }

          console.log(JSON.stringify(sessions))
        ]]
        local result = shell.exec({
          "bun",
          "-e",
          query,
          CLAUDE_PATH,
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
