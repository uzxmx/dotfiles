#!/usr/bin/env bash
# Offline integration test inside Ubuntu. Stub the Docker CLI and image contents.
set -eo pipefail
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
mkdir -p "$sandbox"/{bin,scripts/install,docker/prebuilt,fixture}
cp scripts/install/prebuilt_bundle "$sandbox/scripts/install/"
cd "$sandbox"
export PATH="$sandbox/bin:$PATH"
cat >bin/docker <<'SH'
#!/usr/bin/env bash
set -e
if [[ $1 == --config ]]; then config=$2; shift 2; fi
case "$1" in
  info) ;;
  login)
    [[ ${!#} == --password-stdin && $(cat) == fake-password ]]
    touch "$config/config.json" ;;
  pull) test -e "$config/config.json" ;;
  image) echo "sha256:$(printf '%064d' "$BUILD")" ;;
  create) echo test-container ;;
  cp) echo copied >>copies; tar cf - -C fixture . ;;
  rm) echo removed >>removed ;;
  *) exit 2 ;;
esac
SH
printf '#!/bin/sh\nexec "$@"\n' >bin/sudo
printf '#!/bin/sh\necho amd64\n' >bin/dpkg
chmod +x bin/*
echo 'test -f "$1/valid"' >docker/prebuilt/verify.sh
install_image() {
  printf 'reader\0fake-password\0' | scripts/install/prebuilt_bundle example.test/ns/dotfiles-tools:test
}
touch fixture/valid
export BUILD=1
install_image
current=$(readlink .local/prebuilt/current)
install_image
test "$(wc -l <copies)" -eq 1
export BUILD=2
mv fixture/valid fixture/invalid
if install_image; then exit 1; fi
test "$(readlink .local/prebuilt/current)" = "$current"
test "$(wc -l <removed)" -eq 2
test -z "$(find .local/prebuilt -name '.install.*')"
echo "Installation and rollback checks passed"
