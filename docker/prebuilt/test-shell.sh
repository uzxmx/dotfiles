#!/usr/bin/env bash
# Run after verify.sh has linked the relocated runtimes into mise.
set -eo pipefail
bundle=$(realpath "$1")
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export HOME="$root/home" MISE_OFFLINE=1
mkdir -p "$HOME" "$root"/{scripts/misc,scripts/install,.local/prebuilt}
cp scripts/install/nvim "$root/scripts/install/"
cp -R scripts/lib "$root/scripts/"
cp -R bin_nim "$root/"
cp scripts/misc/{non_intrusive_shell,link_zshrc_platform} "$root/scripts/misc/"
cp tool-versions "$root/"
cp zshrc "$root/.local/.zshrc"
cp -R zsh "$root/.local/.zsh"
ln -s "$bundle" "$root/.local/prebuilt/current"
# Keep plugin downloads out of this offline check.
echo 'zmodload zsh/zpty' >"$root/.local/.zsh_plugins.sh"
cd "$root"
scripts/misc/non_intrusive_shell -s <<'ZSH'
source "$DOTFILES_TARGET_DIR/.zshrc"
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
echo "Prebuilt shell checks passed"
ZSH
