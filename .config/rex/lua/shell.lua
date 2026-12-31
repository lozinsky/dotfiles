local M = {}

function M.exec(argv, opts)
  opts = opts or {}

  local result = assert(rex.exec(argv, {
    cwd = opts.cwd,
    env = { PATH = assert(rex.exec.login_path()) },
  }))

  if not result.ok then
    error(result.stderr, 0)
  end

  return (result.stdout:gsub("\n+$", ""))
end

return M
