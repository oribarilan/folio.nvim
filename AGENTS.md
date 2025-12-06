# Agents Guide

## Build & Test
- No build step required (Lua is interpreted by Neovim)
- Test manually: `nvim test.docx` after adding plugin to config
- Health check: `:checkhealth folio`
- Requires `pandoc` installed on system
- Update `doc/folio.txt` when adding features or changing commands/config
- Keep `README.md` and `CONTRIBUTING.md` up to date with changes

## Code Style
- **Modules**: Use `local M = {}` pattern, return `M` at end
- **Types**: Use LuaCATS annotations (`---@param`, `---@return`, `---@class`, `---@type`)
- **Naming**: `snake_case` for functions/variables, `PascalCase` for classes
- **Imports**: Use `require('folio.module')` at top of file, assign to `local`
- **Error handling**: Return `nil, error_message` or `false, error_message` for failures
- **Notifications**: Use `vim.notify(msg, vim.log.levels.{ERROR|WARN|INFO})`
- **Config access**: Import `folio.config` and use `config.options`
- **Autocmds**: Use `vim.api.nvim_create_autocmd` with named `augroup`
- **User commands**: Use `vim.api.nvim_create_user_command`
- **Buffer options**: Use `vim.bo[buf].option` syntax

## Best Practices
- **File size**: Keep files under 500 lines; split if larger unless justified
- **Single responsibility**: Each file/module should do one thing well
- **Simplicity**: Keep code simple and maintainable; avoid over-engineering
- **No magic**: Prefer explicit over implicit; avoid clever tricks
- **Fail fast**: Validate inputs early, return errors immediately
- **Document public APIs**: Add LuaCATS annotations to all exported functions

## Writing Style
- **Terse comments**: Don't explain obvious things; comments are for "why", not "what"
- **Short names**: Use `path` not `absolute_file_path`, `buf` not `buffer_number`, `ok` not `success`
- **No filler**: Skip redundant `nil` returns, empty else blocks, unnecessary variables
- **Natural flow**: Group related lines together; don't add blank lines between every statement
- **Casual messages**: `'failed to read file'` not `'Failed to read file from disk'`
- **Implicit nil**: Let Lua return nil naturally instead of explicit `return nil`
- **Combine args**: `'-f docx'` reads better than `'-f', 'docx'` in tables
