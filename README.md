# folio.nvim

Because your words deserve better.

## What is folio.nvim?

folio.nvim lets you edit Microsoft Word (.docx) files directly in Neovim using a Markdown-like
experience.

## Features

### Document Elements

| Element                                | Supported |
| -------------------------------------- | --------- |
| Headings                               | ✓         |
| Bold                                   | ✓         |
| Italic                                 | ✓         |
| Lists (ordered/unordered)              | ✓         |
| Nested lists                           | ✓         |
| Paragraphs                             | ✓         |
| Links (with display text)              | ✓         |
| Images (with resize)                   | ✓         |
| Tables                                 | ✓         |
| Code blocks (with syntax highlighting) | ✓         |

### Plugin Capabilities

- Detects when a file is open in another app (e.g., Word) and warns on open/prompts before save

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

### Example

When you open a `.docx` file, you'll see something like this:

```markdown
# Heading 1

## Heading 2

This is a paragraph with **bold** and _italic_ text.

1. First item
2. Second item
3. Third item

- Bullet one
- Bullet two
  - Nested bullet

[Link text](https://example.com)

![Alt text](media/image1.png){width=5.333in height=3.5in}

![Thumbnail](media/image1.png){width=1in height=1in}

| Name  | Age | City     |
| ----- | --- | -------- |
| Alice | 30  | New York |
| Bob   | 25  | Boston   |

> This is a blockquote.

    def hello():
        print("Hello, world!")

Here is some `inline_code` within a sentence.
```

## Default Configuration

The following is the default configuration. You can override any or all of these options.
Folio uses sensible defaults, so you can start with just `require('folio').setup()` as shown above.

```lua
require('folio').setup({
  pandoc_path = 'pandoc',        -- path to pandoc
  notify = true,                 -- show notifications
  locations = {                  -- quick-access directories for :FolioNew
    -- { name = 'Documents', path = '~/Documents' },
    -- { name = 'Work', path = '~/work/docs' },
  },
  locations_include_cwd = true,  -- add cwd to location picker
})
```

## Commands

| Command            | Description                                    |
| ------------------ | ---------------------------------------------- |
| `:FolioNew [name]` | Create new document (picker + filename prompt) |
| `:FolioCheck`      | Check plugin health                            |
| `:FolioInfo`       | Show current document path                     |
| `:FolioReload`     | Reload from disk                               |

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
