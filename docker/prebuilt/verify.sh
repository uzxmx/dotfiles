#!/usr/bin/env bash
set -euo pipefail
bundle=$1
versions=$2
export PATH="$bundle/bin:$bundle/nvim/bin:$PATH"
# On retries rcup has linked .local/.config/mise/config.toml above the bundle.
# Verify only the explicit versions here, without loading or trusting project files.
export MISE_DATA_DIR="$bundle/mise-data" MISE_OFFLINE=1 MISE_NO_CONFIG=1
cd "$bundle"
for tool in mise uv uvx fd rg fzf; do
  "bin/$tool" --version
done
bin/tmux -V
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
