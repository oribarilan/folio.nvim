# folio.nvim justfile

# list available recipes
default:
    @just --list

# run health check
test:
    nvim --headless -c "lua require('folio').setup()" -c "checkhealth folio" -c "qa"
