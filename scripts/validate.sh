#!/usr/bin/env bash
set -euo pipefail
for file in ForeverDE/*.lua; do
    luac5.1 -p "$file"
done
while IFS= read -r file; do
    test -f "ForeverDE/$file"
done < <(tr -d '\r' < ForeverDE/ForeverDE.toc | grep '\.lua$')
lua5.1 tests/run.lua
