#!/usr/bin/env bash
set -euo pipefail
test "$(uname -m)" = x86_64
mkdir -p /bundle/{bin,nvim,node,python}
# Reuse the pinned release versions, including the non-intrusive rg build.
version() {
  local v
  v=$(sed -nE 's/^[[:space:]]*version="?([v0-9][.0-9a-z]+)"?$/\1/p' "install/$1" | tail -1)
  test -n "$v"
  echo "$v"
}
extract() {
  curl -fsSL --retry 4 "$1" | tar -xz -C "$2" --strip-components=1
}
release() {
  extract "https://github.com/$1/releases/download/$2/$3.tar.gz" "$4"
}
v=$(version mise)
release jdx/mise "v$v" "mise-v$v-linux-x64-musl" /bundle
v=$(version uv)
release astral-sh/uv "$v" uv-x86_64-unknown-linux-musl /bundle/bin
release neovim/neovim "$(version nvim)" nvim-linux-x86_64 /bundle/nvim
v=$(version fd)
release sharkdp/fd "v$v" "fd-v$v-x86_64-unknown-linux-musl" /tmp
v=$(version rg)
release BurntSushi/ripgrep "$v" "ripgrep-$v-x86_64-unknown-linux-musl" /tmp
cp /tmp/{fd,rg} /bundle/bin/
curl -fsSL --retry 4 https://github.com/junegunn/fzf/releases/download/v0.60.3/fzf-0.60.3-linux_amd64.tar.gz |
  tar -xz -C /bundle/bin fzf

cp -L "$(command -v zsh-static)" /bundle/bin/zsh
cp -rL /usr/share/zsh/functions /bundle/
mkdir /tmp/tmux-src
v=$(version tmux)
release tmux/tmux "$v" "tmux-$v" /tmp/tmux-src
(cd /tmp/tmux-src && ./configure --enable-static && make -j2 && cp tmux /bundle/bin/)

python=$(awk '$1=="python"{print $2}' tool-versions)
node=$(awk '$1=="nodejs"{print $2}' tool-versions)
printf 'python %s\nnodejs %s\n' "$python" "$node" >/bundle/tool-versions
export UV_PYTHON_INSTALL_DIR=/tmp/python
/bundle/bin/uv python install --no-bin "$python"
cp -a "$UV_PYTHON_INSTALL_DIR/cpython-$python-linux-x86_64-gnu" "/bundle/python/$python"
/bundle/bin/uv pip install --python "/bundle/python/$python/bin/python3" --break-system-packages pip pynvim
# pip's generated entry points can contain the absolute builder path.
for name in pip pip3 "pip${python%.*}"; do
  cat >"/bundle/python/$python/bin/$name" <<'SH'
#!/bin/sh
exec "$(dirname "$(readlink -f "$0")")/python3" -m pip "$@"
SH
  chmod +x "/bundle/python/$python/bin/$name"
done
mkdir "/bundle/node/$node"
curl -fsSL --retry 4 "https://nodejs.org/dist/v$node/node-v$node-linux-x64.tar.xz" |
  tar -xJ -C "/bundle/node/$node" --strip-components=1
