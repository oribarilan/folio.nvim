# folio.nvim

Because your words deserve better.

## What is folio.nvim?
folio.nvim lets you edit Microsoft Word (.docx) files directly in Neovim using a Markdown-like experience.

## Features

| Feature | Supported |
|---------|-----------|
| Headings | ✓ |
| Bold | ✓ |
| Italic | ✓ |
| Lists (ordered/unordered) | ✓ |
| Nested lists | ✓ |
| Paragraphs | ✓ |
| Links (with display text) | ✓ |
| Images | ✓ |
| Tables | ✓ |
| Code blocks (with syntax highlighting) | ✓ |

## Requirements

- Neovim 0.8+
- [Pandoc](https://pandoc.org/)

### Installing Pandoc

```bash
# macOS
brew install pandoc

# Ubuntu/Debian
sudo apt install pandoc

# Windows
winget install pandoc
```

## Installation

### lazy.nvim

```lua
{
  'oribarilan/folio.nvim',
  lazy = false,
  priority = 1000,
  config = function()
    require('folio').setup()
  end,
}
```

### packer.nvim

```lua
use {
  'oribarilan/folio.nvim',
  config = function()
    require('folio').setup()
  end,
}
```

## Usage

```bash
nvim document.docx    # edit existing
nvim newdoc.docx      # create new
```

Edit as Markdown, save with `:w`.

## Configuration

```lua
require('folio').setup({
  pandoc_path = 'pandoc',      -- path to pandoc
  pandoc_read_args = {},       -- extra args for reading
  pandoc_write_args = {},      -- extra args for writing
  notify = true,               -- show notifications
})
```

## Commands

| Command | Description |
|---------|-------------|
| `:FolioCheck` | Check pandoc installation |
| `:FolioInfo` | Show current document path |
| `:FolioReload` | Reload from disk |

## How It Works

Uses [Pandoc](https://pandoc.org/) under the hood:
1. Open: DOCX → Markdown
2. Edit: Normal Markdown editing
3. Save: Markdown → DOCX

Custom formatting (fonts, colors) is not preserved.

## Troubleshooting

Run `:checkhealth folio`

## License

MIT
