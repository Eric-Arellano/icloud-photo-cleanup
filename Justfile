# Each recipe is the one definition of its check: CI runs these rather than repeating them.

# List the recipes
default:
    @just --list

# Lint everything
lint:
    shellcheck .claude/hooks/*.sh

# Run every test
test:
    .claude/hooks/photos-guard.test.sh
