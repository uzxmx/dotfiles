# Zsh 5.3.1 is required.

[ -z "$DOTFILES_DIR" ] && DOTFILES_DIR="$HOME/.dotfiles"
export DOTFILES_DIR

export DOTFILES_TARGET_DIR="${DOTFILES_TARGET_DIR:-$HOME}"

export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

autoload -Uz compinit
if [ -f "$DOTFILES_TARGET_DIR/.zcompdump" ]; then
  if [[ "$OSTYPE" =~ ^darwin.* ]]; then
    [[ $(date +'%j') == $(stat -f '%Sm' -t '%j' "$DOTFILES_TARGET_DIR/.zcompdump") ]]
  else
    [[ $(date +'%j') == $(date -d "$(stat -c '%z' "$DOTFILES_TARGET_DIR/.zcompdump")" +'%j') ]]
  fi
  if [[ $? != 0 ]]; then
    valid_zcompdump=0
  fi
else
  valid_zcompdump=0
fi
if [[ $valid_zcompdump == 0 ]]; then
  compinit
  # On mac, it seems that $DOTFILES_TARGET_DIR/.zcompdump modification time is not updated when
  # executing `compinit`, so we force updating it.
  touch "$DOTFILES_TARGET_DIR/.zcompdump"
else
  compinit -C
fi
unset valid_zcompdump

if [[ -n "$DOTFILES_PREBUILT_DIR" && -s "$DOTFILES_PREBUILT_DIR/plugins/zsh.sh" ]]; then
  source "$DOTFILES_PREBUILT_DIR/plugins/zsh.sh"
elif [[ -f "$DOTFILES_TARGET_DIR/.zsh_plugins.sh" ]]; then
  source "$DOTFILES_TARGET_DIR/.zsh_plugins.sh"
fi
source "$DOTFILES_TARGET_DIR/.zsh/configs.zsh"
source "$DOTFILES_TARGET_DIR/.zsh/aliases.zsh"
source "$DOTFILES_TARGET_DIR/.zsh/completions.zsh"
source "$DOTFILES_TARGET_DIR/.zsh/library.zsh"
source "$DOTFILES_TARGET_DIR/.zsh/misc.zsh"
source "$DOTFILES_TARGET_DIR/.zsh/functions.zsh"

if [[ -n "$DOTFILES_PREBUILT_DIR" && -o interactive ]]; then
  source <("$DOTFILES_PREBUILT_DIR/bin/fzf" --zsh)
elif [[ -f "$DOTFILES_TARGET_DIR/.config/fzf/fzf.zsh" ]]; then
  source "$DOTFILES_TARGET_DIR/.config/fzf/fzf.zsh"
fi
[ -f "$DOTFILES_TARGET_DIR/.zsh/history.zsh" ] && source "$DOTFILES_TARGET_DIR/.zsh/history.zsh"

# Version manager: asdf (default) or mise. Set DOTFILES_VERSION_MANAGER in
# `$DOTFILES_TARGET_DIR/.zshenv.pre.local`, or try it temporarily with
# `DOTFILES_VERSION_MANAGER=mise zsh`.
#
# `mise activate` must run before `$DOTFILES_DIR/bin` is prepended below, and
# `activate_aggressive` must stay off (the default), otherwise mise puts its tool
# paths in front of the wrapper utilities in `$DOTFILES_DIR/bin`.
export ASDF_DATA_DIR="$DOTFILES_TARGET_DIR/.asdf"
if [[ -n "$DOTFILES_PREBUILT_DIR" ]]; then
  mise_bin="$DOTFILES_PREBUILT_DIR/bin/mise"
  if [[ -z "$DOTFILES_PREBUILT_PATH" || ! -x "$mise_bin" ]]; then
    echo "Incomplete prebuilt environment at $DOTFILES_PREBUILT_DIR" >&2
    return 1
  fi
  export DOTFILES_VERSION_MANAGER=mise
  # configs.zsh resets PATH. Restore the pinned runtimes and tools before
  # mise activation so mise sees its bin directory already on PATH.
  PATH="$DOTFILES_PREBUILT_PATH:$PATH"
elif [[ "$DOTFILES_VERSION_MANAGER" == mise ]]; then
  mise_bin="$(whence -p mise || echo "$DOTFILES_TARGET_DIR/bin/mise")"
fi
if [[ "$DOTFILES_VERSION_MANAGER" == mise ]]; then
  if [ -x "$mise_bin" ]; then
    # Drop asdf shims inherited from a parent shell, so they don't silently
    # serve tools that mise doesn't manage.
    path=(${path:#$ASDF_DATA_DIR/shims})
    # Non-interactive prebuilt shells need the pinned runtimes ahead of mise shims.
    if [[ -z "$DOTFILES_PREBUILT_DIR" || -o interactive ]]; then
      eval "$("$mise_bin" activate zsh)"
    fi
  else
    echo "mise not found, falling back to asdf. Run \`$DOTFILES_DIR/scripts/install/mise\` to install it." >&2
    DOTFILES_VERSION_MANAGER=asdf
  fi
  unset mise_bin
fi
if [[ "$DOTFILES_VERSION_MANAGER" != mise ]]; then
  PATH="$ASDF_DATA_DIR/shims:$PATH"
fi

[ -f "$DOTFILES_TARGET_DIR/.zshrc.platform" ] && source "$DOTFILES_TARGET_DIR/.zshrc.platform"
[ -f "$DOTFILES_TARGET_DIR/.zshrc.local" ] && source "$DOTFILES_TARGET_DIR/.zshrc.local"

type -p direnv &>/dev/null && eval "$(direnv hook zsh)"

if [ -z "$PWN_DIR" ]; then
  PWN_DIR="$DOTFILES_TARGET_DIR/.pwn"
fi
export PWN_DIR

PATH="$PWN_DIR/bin:$DOTFILES_TARGET_DIR/bin:$PATH:$DOTFILES_DIR/scripts/misc"

if [ -n "$DOTFILES_NON_INTRUSIVE_MODE" ]; then
  PATH="$DOTFILES_DIR/bin_nim:$PATH"
fi

# To make wrapper utilities in `$DOTFILES_DIR/bin` work, we must add it before
# other paths, such as `$ASDF_DATA_DIR/shims` or paths added by `mise activate`.
#
# Add `$DOTFILES_DIR/bin` before `$DOTFILES_DIR/bin_nim`, so we can override
# utilities from the latter for both intrusive and non-intrusive mode.
#
# Add `$DOTFILES_TARGET_DIR/.local/bin` before `$DOTFILES_DIR/bin`, so we can override
# utilities from the latter for current host.
PATH="$DOTFILES_TARGET_DIR/.local/bin:$DOTFILES_DIR/bin:$PATH"

# zoxide records visited directories (used by `bin/c` and yazi). Keep it at the
# end so its chpwd hook is registered after PATH is fully set up.
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"
