#!/bin/sh
#
# Utilities for installing runtimes (nodejs, python, ruby, etc.). Despite the
# name, `install_plugin_package` also supports mise, which is used when
# DOTFILES_VERSION_MANAGER is mise. Package names follow asdf plugin names.

plugin_installed() {
  asdf plugin list | grep "$1" &>/dev/null
}

parse_package_version() {
  grep "^$1 " "$DOTFILES_DIR/tool-versions" | cut -d ' ' -f 2 | head -1
}

_ruby_ffi_workaround() {
  # error: call to undeclared function 'ffi_prep_closure'
  # Ref: https://github.com/ffi/ffi/issues/869
  export RUBY_CFLAGS=-DUSE_FFI_CLOSURE_ALLOC
}

# Map an asdf plugin name to the corresponding mise tool name.
_mise_tool_name() {
  case "$1" in
    nodejs)
      echo node
      ;;
    golang)
      echo go
      ;;
    *)
      echo "$1"
      ;;
  esac
}

# Install a package by mise. If asdf has already installed the same version, link
# it into mise instead of installing it again, unless MISE_NO_ASDF_LINK is set.
#
# Set `mise_install_fn` to a function name to replace the final `mise install`
# step. The function is called with the mise tool name and the version.
#
# @params
#   $1: asdf plugin name
#   $2: package version
_mise_install_package() {
  local plugin="$1"
  local package_version="$2"
  local tool="$(_mise_tool_name "$plugin")"

  if ! check_command mise &>/dev/null; then
    abort "Please install 'mise' first by running '$DOTFILES_DIR/scripts/install/mise'."
  fi

  if mise where "$tool@$package_version" &>/dev/null; then
    echo "$tool@$package_version is already installed by mise."
    return
  fi

  local asdf_path="${ASDF_DATA_DIR:-${DOTFILES_TARGET_DIR:-$HOME}/.asdf}/installs/$plugin/$package_version"
  if [ -z "$MISE_NO_ASDF_LINK" ] && [ -d "$asdf_path" ]; then
    mise link "$tool@$package_version" "$asdf_path"
    echo "Linked from asdf: $tool@$package_version -> $asdf_path"
    return
  fi

  if [ -n "$mise_install_fn" ]; then
    "$mise_install_fn" "$tool" "$package_version"
  else
    mise install "$tool@$package_version"
  fi
}

# Install a package by asdf, or by mise when DOTFILES_VERSION_MANAGER is mise.
#
# @params
#   $1: asdf plugin name
#   $2: optional package version. Defaults to the one in `$DOTFILES_DIR/tool-versions`
install_plugin_package() {
  local plugin="$1"
  local package_version="$2"
  if [ "$DOTFILES_VERSION_MANAGER" != mise ] && ! plugin_installed "$plugin"; then
    case "$plugin" in
      ruby)
        asdf plugin add "$plugin" https://github.com/uzxmx/asdf-ruby.git
        ;;
      # java)
      #   # asdf plugin add "$plugin" https://github.com/uzxmx/asdf-java.git
      #   "$DOTFILES_DIR/bin/hub" download -d "$DOTFILES_TARGET_DIR/.asdf/plugins/java" halcyon/asdf-java 7a04f7c1a615370cc639d3ee02a91e99ecca27b5
      #   ;;
      # golang)
      #   "$DOTFILES_DIR/bin/hub" download -d "$DOTFILES_TARGET_DIR/.asdf/plugins/golang" kennyp/asdf-golang 9297fbefb1f95aaeadfd872b53d28e355a3e67e5
      #   ;;
      *)
        asdf plugin add "$plugin"
        ;;
    esac
  fi

  if [ -z "$package_version" ]; then
    package_version="$(parse_package_version $plugin)"
  fi
  if [ -z "$package_version" ]; then
    abort "No version specified for $plugin, and none found in $DOTFILES_DIR/tool-versions."
  fi

  if is_mac; then
    if [ "$plugin" = "ruby" ]; then
      case "$package_version" in
        2.4.10)
          local ssldir="$(brew --prefix openssl@1.1 2>/dev/null || true)"
          export RUBY_CONFIGURE_OPTS="--with-openssl-dir=$ssldir"

          _ruby_ffi_workaround
          ;;
        2.7.1)
          _ruby_ffi_workaround
          ;;
      esac
    fi
  fi

  if [ "$DOTFILES_VERSION_MANAGER" = mise ]; then
    _mise_install_package "$plugin" "$package_version"
  else
    asdf install "$plugin" "$package_version"
  fi
}

# Check the activated bundle without installing anything or using asdf shims.
check_prebuilt_runtimes() {
  local plugin tool version runtime
  [[ "$DOTFILES_VERSION_MANAGER" == mise && "$(type -P mise)" -ef "$DOTFILES_PREBUILT_DIR/bin/mise" ]] || return 1
  for plugin in python nodejs; do
    tool=$(_mise_tool_name "$plugin")
    version=$(parse_package_version "$plugin")
    runtime="$DOTFILES_PREBUILT_DIR/$tool/$version"
    if ! [[ "$(find_package_path "$plugin")" -ef "$runtime" && "$(type -P "$tool")" -ef "$runtime/bin/$tool" ]]; then
      echo "Expected $tool@$version from $runtime" >&2
      return 1
    fi
  done
}

find_package_path() {
  if [ "$DOTFILES_VERSION_MANAGER" = mise ]; then
    local pinned
    pinned="$(parse_package_version "$1")"
    if [ -n "$pinned" ] && [[ $pinned =~ ${2:-.*} ]]; then
      mise where "$(_mise_tool_name "$1")@$pinned" 2>/dev/null || true
    fi
    return 0
  fi
  local version="$("$DOTFILES_DIR/bin/asdf" - list "$1" | awk '{gsub(/[ *]/,"");print;}' | grep "$2" | tail -1)"
  if [ -n "$version" ]; then
    "$DOTFILES_DIR/bin/asdf" - where "$1" "$version"
  fi
}
