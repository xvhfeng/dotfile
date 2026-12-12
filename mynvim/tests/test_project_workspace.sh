#!/usr/bin/env bash
set -euo pipefail

test_root=$(cd "$(dirname "$0")/.." && pwd)
cd "$test_root"

nvim --headless \
  -c 'lua local ok, err = pcall(dofile, "tests/project_workspace_spec.lua"); if not ok then vim.api.nvim_err_writeln(err); vim.cmd("cquit 1") end' \
  -c 'qa!'
