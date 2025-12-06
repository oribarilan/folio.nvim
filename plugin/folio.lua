-- Prevent double-loading and disable zip.vim for docx files
-- (docx is just a zip file, and vim's built-in zip plugin will try to handle it)

if vim.g.loaded_folio then
  return
end
vim.g.loaded_folio = true

-- strip .docx from zip.vim's extension list before it loads
if not vim.g.loaded_zipPlugin then
  local ext = vim.g.zipPlugin_ext or ''
  ext = ext:gsub(',?%*%.docx', ''):gsub('%*%.docx,?', '')
  vim.g.zipPlugin_ext = ext
end
