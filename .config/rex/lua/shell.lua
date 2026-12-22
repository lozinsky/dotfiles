local M = {}
local LOGIN_SHELL_PATH = assert(rex.exec({ "/bin/zsh", "-lc", 'printf %s "$PATH"' })).stdout

function M.exec(argv, opts)
  opts = opts or {}

  local result = assert(rex.exec(argv, {
    cwd = opts.cwd,
    env = { PATH = LOGIN_SHELL_PATH },
  }))

  if not result.ok then
    error(result.stderr, 0)
  end

  return (result.stdout:gsub("\n+$", ""))
end

return M
