# Contributing to folio.nvim

## Development Setup

Clone and install locally with lazy.nvim:

```lua
{
  dir = '~/path/to/folio.nvim',
  lazy = false,
  priority = 1000,
  config = function()
    require('folio').setup()
  end,
}
```

## Testing

```bash
# open a test docx file
nvim demo/demo.docx

# run health check
:checkhealth folio
```

## Project Structure

```
lua/folio/
  init.lua      -- entry point, setup(), commands
  config.lua    -- configuration
  pandoc.lua    -- pandoc wrapper
  autocmds.lua  -- file read/write handling
  health.lua    -- :checkhealth support
plugin/
  folio.lua     -- plugin loader
doc/
  folio.txt     -- vimdoc help
```

## Code Style

See `AGENTS.md` for detailed guidelines. Key points:

- Use `local M = {}` module pattern
- Add LuaCATS annotations to public functions
- Keep files under 500 lines
- Write terse comments (explain "why", not "what")
- Use short variable names (`path`, `buf`, `ok`)

## Making Changes

1. Update the code
2. Test with `nvim demo/demo.docx`
3. Run `:checkhealth folio`
4. Update `doc/folio.txt` if adding commands/config
5. Update `README.md` if user-facing behavior changes

## Dependencies

- Neovim 0.8+
- Pandoc (for docx conversion)
