# Sourced by setup_remote. Resolve the destination once for both SSH sessions.
if [ -z "$ACR_USERNAME" ] || [ -z "$ACR_PASSWORD" ] || [ -z "$DOCKER_ACR_NAMESPACE" ]; then
  echo "Set ACR_USERNAME, ACR_PASSWORD and DOCKER_ACR_NAMESPACE for --prebuilt" >&2
  exit 1
fi
registry=${DOCKER_ACR_REGISTRY:-registry.cn-shanghai.aliyuncs.com}
namespace=$DOCKER_ACR_NAMESPACE
if [[ ! $registry =~ ^[a-zA-Z0-9.-]+$ || ! $namespace =~ ^[a-z0-9_.-]+$ ||
      ! $prebuilt_tag =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]; then
  echo "Invalid ACR registry, namespace or tag" >&2
  exit 1
fi
image="$registry/$namespace/dotfiles-tools:$prebuilt_tag"
# Keep the secrets out of child environments (including ssh and its helpers).
export -n ACR_USERNAME ACR_PASSWORD
connection=(ssh)
if [ -n "$use_vagrant" ]; then
  connection=(vagrant ssh --)
fi
if [ -n "$ssh_opts" ]; then
  parse_shell_opts ssh_opts_arr "$ssh_opts"
  connection+=("${ssh_opts_arr[@]}")
elif [ -z "$use_vagrant" ]; then
  create_tmpfile selection
  "$DOTFILES_DIR/scripts/bin/select-ssh-host" "$selection"
  {
    read -r label
    command_line=$("$DOTFILES_DIR/scripts/bin/build-ssh-cmd" "$label")
    parse_shell_opts connection "${command_line:-ssh $label}"
    while IFS= read -r option; do connection+=("$option"); done
  } <"$selection"
fi

# Send NUL-delimited credentials with no PTY echo. The interactive session
# immediately opens and unlinks the private file before starting setup.
auth_file=$(printf '%s\0%s\0' "$ACR_USERNAME" "$ACR_PASSWORD" |
  "${connection[@]}" -T 'set -e; f=$(mktemp /tmp/dotfiles-auth.XXXXXXXXXXXX)
    if cat >"$f"; then echo "$f"; else rm -f "$f"; exit 1; fi')
unset ACR_PASSWORD ACR_USERNAME
[[ $auth_file =~ ^/tmp/dotfiles-auth\.[a-zA-Z0-9]{12}$ ]] || exit 1
remote_cmd="script=\$(mktemp /tmp/dotfiles-setup.XXXXXXXXXXXX)
trap 'rm -f \"\$script\"' EXIT
echo $encoded | base64 -d >\"\$script\"
bash \"\$script\" --prebuilt-image '$image' ${opts[*]}"
forward=()
if [ -z "$no_proxy" ]; then forward=(-R "8123:$proxy"); fi
if "${connection[@]}" -tt "${forward[@]}" \
    "set -e; exec 3<$auth_file; rm -f $auth_file; $remote_cmd"; then
  exit 0
else
  status=$?
  "${connection[@]}" -T "rm -f $auth_file" || true
  exit "$status"
fi
