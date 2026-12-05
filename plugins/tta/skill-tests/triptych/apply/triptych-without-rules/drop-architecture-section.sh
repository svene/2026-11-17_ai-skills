#!/usr/bin/env bash
# Deletes the README's `## Architecture` section, up to the next `## ` heading, and commits.
set -euo pipefail
cd "$1"
grep -q '^## Architecture$' README.md
awk '/^## /{skip=($0=="## Architecture")} !skip' README.md >README.md.new && mv README.md.new README.md
! grep -q '^## Architecture$' README.md
grep -q '^## Operations$' README.md
git commit -qam "Trim the README"
