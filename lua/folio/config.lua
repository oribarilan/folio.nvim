---@class FolioConfig
---@field pandoc_path string
---@field pandoc_read_args string[]
---@field pandoc_write_args string[]
---@field notify boolean

local M = {}

local defaults = {
  pandoc_path = 'pandoc',
  pandoc_read_args = {},
  pandoc_write_args = {},
  notify = true,
}

---@type FolioConfig
M.options = vim.deepcopy(defaults)

---@param opts? FolioConfig
function M.setup(opts)
  M.options = vim.tbl_deep_extend('force', defaults, opts or {})
end

return M
