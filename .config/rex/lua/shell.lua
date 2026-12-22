local M = {}
local LOGIN_SHELL_PATH = assert(rex.exec({ "/bin/zsh", "-lc", 'printf %s "$PATH"' })).stdout

function M.exec(argv, opts)
  opts = opts or {}

  local r, err = rex.exec(argv, {
    cwd = opts.cwd,
    env = { PATH = LOGIN_SHELL_PATH },
  })

  if r == nil then
    error(err, 0)
  end

  if not r.ok then
    error(r.stderr, 0)
  end

  return (r.stdout:gsub("\n+$", ""))
end

return M
