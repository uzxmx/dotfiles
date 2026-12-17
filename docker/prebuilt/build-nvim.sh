#!/usr/bin/env bash
set -euo pipefail
export DOTFILES_PREBUILT_DIR=/bundle GIT_TERMINAL_PROMPT=0
mkdir -p /bundle/nvim/{autoload,plugged}
curl -fsSL --retry 4 https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim \
  -o /bundle/nvim/autoload/plug.vim
/bundle/nvim/bin/nvim --headless -n -i NONE --noplugin -u nvim-plugins.lua -c cquit -- plug.vim install
node=$(awk '$1=="nodejs"{print $2}' /bundle/tool-versions)
export PATH="/bundle/node/$node/bin:$PATH"
(cd /bundle/nvim/plugged/markdown-preview.nvim/app && npx --yes yarn@1.22.22 install --frozen-lockfile)
find /bundle/nvim/plugged -name .git -prune -exec rm -rf {} +
