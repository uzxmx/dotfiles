#!/usr/bin/env bash
set -euo pipefail
export GIT_TERMINAL_PROMPT=0
export ANTIBODY_HOME=/bundle/plugins/zsh
mkdir -p "$ANTIBODY_HOME" /bundle/plugins/tmux
/bundle/bin/antibody bundle <plugins.txt |
  sed 's|/bundle/plugins/|"${DOTFILES_PREBUILT_DIR}/plugins"/|g' >/bundle/plugins/zsh.sh
test -s /bundle/plugins/zsh.sh
cp plugins.txt /bundle/plugins/
awk -F"'" '/^set-option -g @plugin / {print $2}' tmux.conf >tmux-plugins.txt
while read -r plugin; do
  git clone --depth 1 "https://github.com/$plugin" "/bundle/plugins/tmux/${plugin##*/}"
done <tmux-plugins.txt
test -x /bundle/plugins/tmux/tpm/tpm
find /bundle/plugins -name .git -prune -exec rm -rf {} +
