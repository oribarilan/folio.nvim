# folio.nvim justfile

# list available recipes
default:
    @just --list

# run all tests
test:
    nvim --headless -u tests/minimal_init.lua \
        -c "PlenaryBustedDirectory tests/folio {minimal_init = 'tests/minimal_init.lua'}"

# run a single test file
test-file file:
    nvim --headless -u tests/minimal_init.lua \
        -c "PlenaryBustedFile {{ file }}"

# run health check
health:
    nvim --headless -c "lua require('folio').setup()" -c "checkhealth folio" -c "qa"
