#!/usr/bin/env bash
# Run after verify.sh has linked the relocated runtimes into mise.
set -eo pipefail
bundle=$(realpath "$1")
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME="$root/home" MISE_OFFLINE=1 TERM=xterm-256color
unset TMUX TMUX_PLUGIN_MANAGER_PATH XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME
mkdir -p "$HOME" "$root"/{scripts/misc,scripts/install,.local/prebuilt}
cp scripts/install/{nvim,tmux} "$root/scripts/install/"
cp -R scripts/lib "$root/scripts/"
cp -R bin_nim "$root/"
cp scripts/misc/{non_intrusive_shell,link_zshrc_platform,gen_vimrc,gen_coc_settings} "$root/scripts/misc/"
cp tool-versions "$root/"
mkdir -p "$root/config" "$root/.local/.config"
cp -R config/{nvim,tmux} "$root/config/"
cp -R "$root/config/"* "$root/.local/.config/"
cp -R vim "$root/vim"
ln -s "$root/vim" "$root/.local/.vim"
# The optional system clipboard package is outside this offline test.
printf '#!/bin/sh\nexit 1\n' >"$root/bin_nim/sudo"
chmod +x "$root/bin_nim/sudo"
cp docker/prebuilt/test-nvim.lua "$root/"
cp zshrc "$root/.local/.zshrc"
cp -R zsh "$root/.local/.zsh"
ln -s "$bundle" "$root/.local/prebuilt/current"
test -x "$bundle/bin/jq"
test -s "$bundle/plugins/zsh.sh"
test -d "$bundle/nvim/plugged"
cd "$root"
scripts/misc/non_intrusive_shell -s <<'ZSH'
source "$DOTFILES_TARGET_DIR/.zshrc"
# Pure's title hook writes each command to the CI log.
preexec_functions=()
set -e
[[ "$DOTFILES_VERSION_MANAGER" == mise ]]
[[ "$MISE_DATA_DIR" == "$DOTFILES_PREBUILT_DIR/mise-data" ]]
bash -ec 'source scripts/lib/asdf.sh; check_prebuilt_runtimes'
python -c 'import pynvim'
node --version
# A broken manager selection must stop before the normal installers run.
if DOTFILES_VERSION_MANAGER=asdf scripts/install/nvim --do-all-steps >failure.log 2>&1; then
  exit 1
fi
grep -q 'Prebuilt runtimes unavailable' failure.log
[[ ! -e "$DOTFILES_TARGET_DIR/.zsh_plugins.sh" ]]
for fn in async_start_worker prompt_pure_setup _zsh_autosuggest_start; do
  (( $+functions[$fn] ))
done
[[ "$fpath" == *zsh-completions*/src* ]]
echo '{"ok":true}' | jq -e .ok

scripts/install/nvim --do-all-steps
[[ -s "$DOTFILES_TARGET_DIR/.config/nvim/coc-settings.json" ]]
nvim --headless -i NONE '+luafile test-nvim.lua' '+qa!'
test -f nvim-ok
[[ ! -d "$DOTFILES_TARGET_DIR/.vim/plugged" ]]

scripts/install/tmux --install-plugins
[[ ! -d "$DOTFILES_TARGET_DIR/.config/tmux/plugins" ]]
socket="$PWD/server"
tmux -S "$socket" new-session -d 'sleep 60'
trap 'tmux -S "$socket" kill-server' EXIT
# TPM initializes plugins asynchronously during server startup.
for i in {1..100}; do
  tmux -S "$socket" list-keys >bindings
  if grep -q 'tmux-resurrect' bindings && [[ "$(tmux -S "$socket" show -gv status-right)" == *continuum* ]]; then
    break
  fi
  sleep 0.1
done
grep -q 'tpm/bindings/install_plugins' bindings
grep -q tmux-resurrect bindings
grep -Eq 'root +C-h .*select-pane' bindings
[[ "$(tmux -S "$socket" show -gv status-right)" == *continuum* ]]
[[ "$(tmux -S "$socket" show-environment -g TMUX_PLUGIN_MANAGER_PATH)" == "TMUX_PLUGIN_MANAGER_PATH=$DOTFILES_PREBUILT_DIR/plugins/tmux/" ]]
echo "Prebuilt shell checks passed"
ZSH
