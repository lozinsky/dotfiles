local agent = require("lua.agent")
local project = require("lua.project")
local shell = require("lua.shell")

local HOME_PATH = os.getenv("HOME")
local CLAUDE_PATH = HOME_PATH .. "/.claude"

local function open(cwd, session_id)
  agent.open({
    cwd = cwd,
    worktree_current = function(main)
      local argv = session_id and { "claude", "-r", session_id } or { "claude" }

      project.open({ cwd = cwd, argv = argv, root = main })
    end,
    worktree_new = function()
      local argv = session_id and { "claude", "-r", session_id, "-w" } or { "claude", "-w" }

      project.open({ cwd = cwd, argv = argv })
    end,
  })
end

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
          command = { "claude" },
        },
      }),
    })

    if split == nil then
      error(err, 0)
    end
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
          import { open } from "node:fs/promises"
          import { basename } from "node:path"

          const [, cwd, limit, offset] = Bun.argv
          const glob = new Bun.Glob("projects/*/*.jsonl")
          const files = Array.from(
            glob.scanSync({ cwd, absolute: true }),
            path => Bun.file(path)
          )

          files.sort((a, b) => b.lastModified - a.lastModified)

          const sessions = []
          let skip = Number(offset)

          for (const file of files) {
            const fields = {}
            const handle = await open(file.name)

            try {
              for await (const line of handle.readLines()) {
                let entry

                try {
                  entry = JSON.parse(line)
                } catch {
                  continue
                }

                if (entry?.type === "worktree-state") {
                  fields.cwd = entry.worktreeSession?.originalCwd ?? fields.worktreeSession?.originalCwd ?? fields.cwd
                  fields.worktreeSession = entry.worktreeSession
                }

                for (const key of ["cwd", "customTitle", "aiTitle", "lastPrompt"]) {
                  if (entry?.[key]) fields[key] = entry[key]
                }
              }
            } finally {
              await handle.close()
            }

            if (!fields.cwd) continue
            if (skip > 0) {
              skip--
              continue
            }

            const id = basename(file.name, ".jsonl")
            const title = fields.customTitle || fields.aiTitle || fields.lastPrompt || id
            const { worktreePath, originalCwd } = fields.worktreeSession ?? {}

            if (worktreePath) {
              fields.cwd = existsSync(worktreePath + "/.git") ? worktreePath : originalCwd ?? fields.cwd
            }

            sessions.push({
              id,
              title: Array.from(title).slice(0, 120).join(""),
              subtitle: fields.cwd,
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
      open(session.subtitle, session.id)
    end
  end,
})
