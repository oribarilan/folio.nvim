-- minimal init for running tests
vim.opt.rtp:append('.')

-- find plenary.nvim in common plugin manager locations
local plenary_paths = {
  vim.fn.stdpath('data') .. '/lazy/plenary.nvim',
  vim.fn.stdpath('data') .. '/site/pack/packer/start/plenary.nvim',
  vim.fn.stdpath('data') .. '/site/pack/vendor/start/plenary.nvim',
  vim.fn.stdpath('data') .. '/plugged/plenary.nvim',
  os.getenv('HOME') .. '/.local/share/nvim/lazy/plenary.nvim',
}
for _, path in ipairs(plenary_paths) do
  if vim.fn.isdirectory(path) == 1 then
    vim.opt.rtp:append(path)
    break
  end
end

vim.cmd('runtime plugin/plenary.vim')
