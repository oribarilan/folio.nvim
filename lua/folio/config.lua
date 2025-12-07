---@class FolioLocation
---@field name string
---@field path string

---@class FolioConfig
---@field pandoc_path string
---@field notify boolean
---@field locations FolioLocation[]
---@field locations_include_cwd boolean

local M = {}

local defaults = {
  pandoc_path = 'pandoc',
  notify = true,
  locations = {},
  locations_include_cwd = true,
}

---@type FolioConfig
M.options = vim.deepcopy(defaults)

---@param opts? FolioConfig
function M.setup(opts)
  opts = opts or {}

  -- validate locations
  local valid = {}
  local seen_names, seen_paths = {}, {}
  for _, loc in ipairs(opts.locations or {}) do
    if not loc.name or not loc.path then
      vim.notify('folio: location missing name or path', vim.log.levels.WARN)
    elseif loc.path == '' then
      vim.notify('folio: location has empty path', vim.log.levels.WARN)
    elseif vim.fn.isdirectory(vim.fn.expand(loc.path)) == 0 then
      vim.notify('folio: location path does not exist: ' .. loc.path, vim.log.levels.WARN)
    elseif seen_names[loc.name] then
      vim.notify('folio: duplicate location name: ' .. loc.name, vim.log.levels.WARN)
    elseif seen_paths[loc.path] then
      vim.notify('folio: duplicate location path: ' .. loc.path, vim.log.levels.WARN)
    else
      table.insert(valid, loc)
      seen_names[loc.name] = true
      seen_paths[loc.path] = true
    end
  end
  opts.locations = valid

  M.options = vim.tbl_deep_extend('force', defaults, opts)
end

return M
