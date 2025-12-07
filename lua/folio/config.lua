---@class FolioLocation
---@field name string
---@field path string

---@class FolioExperimentalComments
---@field enabled boolean
---@field author? string

---@class FolioExperimental
---@field comments boolean|FolioExperimentalComments

---@class FolioConfig
---@field pandoc_path string
---@field notify boolean
---@field locations FolioLocation[]
---@field locations_include_cwd boolean
---@field experimental FolioExperimental

local M = {}

local defaults = {
  pandoc_path = 'pandoc',
  notify = true,
  locations = {},
  locations_include_cwd = true,
  experimental = {
    comments = false,
  },
}

---@type FolioConfig
M.options = vim.deepcopy(defaults)

-- unknown keys to warn about after UI is ready
M._unknown_keys = {}

---@param opts? FolioConfig
function M.setup(opts)
  opts = opts or {}

  -- collect unknown top-level keys (warn later when opening a file)
  local known = { 'pandoc_path', 'notify', 'locations', 'locations_include_cwd', 'experimental' }
  for key in pairs(opts) do
    if not vim.tbl_contains(known, key) then
      table.insert(M._unknown_keys, key)
    end
  end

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
