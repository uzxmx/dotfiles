#!/usr/bin/env bash
set -euo pipefail
bundle=$1
versions=$2
export PATH="$bundle/bin:$bundle/nvim/bin:$PATH"
# On retries rcup has linked .local/.config/mise/config.toml above the bundle.
# Verify only the explicit versions here, without loading or trusting project files.
export MISE_DATA_DIR="$bundle/mise-data" MISE_OFFLINE=1 MISE_NO_CONFIG=1
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
cd "$bundle"
if [ -d nvim/plugged ]; then
  test -s nvim/autoload/plug.vim
  test -s nvim/plugged/markdown-preview.nvim/app/node_modules/@chemzqm/neovim/package.json
  DOTFILES_PREBUILT_DIR="$bundle" nvim/bin/nvim --headless -n -i NONE --noplugin \
    -u "$repo/docker/prebuilt/nvim-plugins.lua" -c cquit -- "$repo/vim/plugins.vim"
fi
for tool in mise uv uvx fd rg fzf; do
  "bin/$tool" --version
done
# Older tags predate jq.
if [ -e bin/jq ]; then
  echo '{"value":42}' | bin/jq -e '.value == 42' >/dev/null
fi
bin/tmux -V
if [ -d plugins ]; then
  test -s plugins/zsh.sh
  cmp plugins/plugins.txt "$repo/zsh/plugins.txt"
  bin/zsh -n plugins/zsh.sh
  test -x plugins/tmux/tpm/tpm
  while read -r plugin; do
    test -d "plugins/tmux/${plugin##*/}"
  done < <(awk -F"'" '/^set-option -g @plugin / {print $2}' "$repo/config/tmux/tmux.conf")
fi
# Older image tags rely on the standalone antibody installer.
if [ -e bin/antibody ]; then bin/antibody --version; fi
bin/zsh --version
FPATH=$(find "$bundle/functions" -type d | paste -sd: -) bin/zsh -fc \
  'autoload -Uz compaudit compinit && compaudit && compinit -D &&
   zmodload zsh/zle zsh/zpty zsh/regex zsh/stat zsh/system && [[ linux =~ ^lin ]]'
nvim/bin/nvim --headless -u NONE '+lua assert(vim.env.VIMRUNTIME ~= nil)' +qa
for plugin in python nodejs; do
  version=$(awk -v name="$plugin" '$1==name {print $2; exit}' "$versions")
  if ! grep -Fxq "$plugin $version" tool-versions; then
    echo "Bundle does not match $plugin $version in $versions. Rebuild or use --no-prebuilt." >&2
    exit 1
  fi
  tool=${plugin%js}
  runtime="$bundle/$tool/$version"
  if ! mise where "$tool@$version" >/dev/null 2>&1; then
    mise link "$tool@$version" "$runtime"
  fi
  test "$(realpath "$(mise where "$tool@$version")")" = "$runtime"
  if [ "$tool" = python ]; then
    "$runtime/bin/python" -c 'import ssl, sqlite3, ctypes, lzma, pynvim'
    "$runtime/bin/pip" --version
  else
    PATH="$runtime/bin:$PATH" "$runtime/bin/npm" --version
    test "$("$runtime/bin/node" -v)" = "v$version"
  fi
done
