#!/usr/bin/env bash
# Exercise the transport without a network connection, Docker or live credentials.
set -eo pipefail
export DOTFILES_DIR=$(cd "$(dirname "$0")/../.." && pwd -P)
export HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
mkdir -p "$HOME/.ssh" "$HOME/bin" "$HOME/tmp/dotfiles/scripts/"{install,misc}
export PATH="$HOME/bin:$PATH"
printf "ssh-rsa fake key's comment\n" >"$HOME/.ssh/id_rsa.pub"
export DOCKER_ACR_NAMESPACE=sample DOCKER_ACR_REGISTRY=example.test
export ACR_USERNAME='reader@test' ACR_PASSWORD='fake-secret $() ! \ "'
printf '%s\0%s\0' "$ACR_USERNAME" "$ACR_PASSWORD" >"$HOME/expected"
cat >"$HOME/bin/ssh" <<'SH'
#!/usr/bin/env bash
set -e
[[ -z $ACR_PASSWORD && -z $ACR_USERNAME ]]
[[ $* != *fake-secret* && $* != *reader@test* ]]
case "$*" in
  *-tt*) bash -c "${!#}" ;;
  *-T*) bash -c "${!#}" ;;
  *) exit 2 ;;
esac
SH
cat >"$HOME/tmp/dotfiles/scripts/install/prebuilt_bundle" <<'SH'
#!/usr/bin/env bash
set -e
[[ $1 == example.test/sample/dotfiles:sha-test ]]
cmp "$HOME/expected" -
touch "$HOME/verified"
SH
cat >"$HOME/tmp/dotfiles/scripts/misc/add_ssh_pub_key" <<'SH'
#!/usr/bin/env bash
[[ $SSH_PUB_KEY == "$(cat "$HOME/.ssh/id_rsa.pub")" ]]
SH
for cmd in sudo git; do
  printf '#!/bin/sh\nexit 0\n' >"$HOME/bin/$cmd"
done
printf '#!/bin/sh\necho tester\n' >"$HOME/bin/whoami"
printf '#!/bin/sh\ncat >/dev/null\n' >"$HOME/tmp/dotfiles/scripts/misc/non_intrusive_shell"
chmod +x "$HOME"/bin/* "$HOME"/tmp/dotfiles/scripts/*/*
setup=("$DOTFILES_DIR/bin/ssh-utils" sd -o user@host --no-proxy --no-swap --prebuilt-tag sha-test)
"${setup[@]}" -D >"$HOME/dry-run"
bash -n "$HOME/dry-run"
! grep -q fake-secret "$HOME/dry-run" || exit 1
if ACR_PASSWORD='' "${setup[@]}" >/dev/null 2>&1; then exit 1; fi
if "${setup[@]}" --prebuilt-tag 'bad;tag' >/dev/null 2>&1; then exit 1; fi
"${setup[@]}"
test -f "$HOME/verified"
echo "SSH transport passed"

# Reproduce a failed first run with a file at .local/bin and empty plugin output.
root="$HOME/shell"
target="$root/.local"
bundle="$target/prebuilt/current"
mkdir -p "$root"/{bin,bin_nim,scripts/misc,zsh} "$bundle"/{bin,functions}
cp -R "$DOTFILES_DIR"/scripts/{lib,antibody} "$root/scripts/"
cp "$DOTFILES_DIR"/scripts/misc/{non_intrusive_shell,link_zshrc_platform} "$root/scripts/misc/"
cp "$DOTFILES_DIR/bin/antibody" "$root/bin/"
cp "$DOTFILES_DIR/bin_nim/zsh" "$root/bin_nim/"
echo example/plugin >"$root/zsh/plugins.txt"
touch "$target/.zshrc" "$target/.zsh_plugins.sh" "$bundle/tool-versions"
echo original >"$target/bin"
printf '#!/bin/sh\nexit 0\n' >"$bundle/bin/zsh"
cat >"$bundle/bin/antibody" <<'SH'
#!/bin/sh
if [ "$1" = bundle ]; then
  echo plugins
  test -z "$FAIL_BUNDLE"
fi
SH
chmod +x "$bundle"/bin/*
shell="$root/scripts/misc/non_intrusive_shell"
if FAIL_BUNDLE=1 "$shell"; then exit 1; fi
test -d "$target/bin"
test "$(cat "$target"/bin-backup.*/bin)" = original
test ! -s "$target/.zsh_plugins.sh"
"$shell"
test "$(cat "$target/.zsh_plugins.sh")" = plugins
FAIL_BUNDLE=1 "$shell"
echo "Shell recovery and plugin retry passed"
