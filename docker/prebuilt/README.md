# Prebuilt tools for ssh-utils sd

The private image targets Ubuntu amd64. The workflow builds on Ubuntu 22.04
and checks the extracted files in Ubuntu 22.04 and 24.04 with networking disabled.
The image includes mise, uv, uvx, Python with pip and pynvim, Node.js with npm,
Neovim, tmux, Zsh, antibody, fzf, fd, ripgrep and jq. Zsh is built from the
source tag pinned in `scripts/install/zsh` with modules linked into the static
binary. The shell sets `FPATH` to the relocated functions from the same build.

The image includes vim-plug, the plugins declared in `vim/plugins.vim` and
the Markdown preview Node dependencies. Neovim uses the activated plugin
directory directly. Configuration, snippets and generated runtime paths
stay with the checkout. Rebuild to update plugins or change their list.

Antibody builds the Zsh loader from `zsh/plugins.txt`. TPM and all plugins in
`config/tmux/tmux.conf` load from the active bundle. Existing local plugin
directories are left alone. Restart the tmux server to pick up a new image.

## Publish

Create a private ACR repository named `dotfiles`. In the **dotfiles**
GitHub repository configure the Actions secrets `ACR_REGISTRY`, `ACR_NAMESPACE`,
`ACR_USERNAME` and `ACR_PASSWORD`. Use the Registry hostname without a scheme
and a Registry password with push access. Secrets in the separate
`docker-acr-mirror` repository do not carry over.

Push the workflow and scripts together with the intended `tool-versions` file.
Relevant changes trigger the build. You can also run **Build Ubuntu dotfiles
tools** manually. Successful default branch runs publish `sha-<full commit SHA>`
and `latest`. The remote bootstrap clones the default branch on new hosts.
Existing checkouts must also contain these scripts and matching runtime versions.

## Install

Export the following variables on the Mac. Set `ACR_PASSWORD` to the fixed
Registry password through your local environment. Prefer a pull-only account
and only use trusted hosts.

```sh
export ACR_REGISTRY=registry.cn-shanghai.aliyuncs.com
export ACR_NAMESPACE=your-namespace
export ACR_USERNAME=your-reader
# ACR_PASSWORD must already be exported.
ssh-utils sd -o ubuntu@host --prebuilt
ssh-utils sd -f --prebuilt-tag "sha-$(git rev-parse HEAD)"
```

Replace the example hostname with your ACR endpoint. The first SSH connection
writes credentials to a private temporary file. The second opens and unlinks it
before setup, preserving an interactive terminal for sudo. An interruption
between connections can leave a `/tmp/dotfiles-auth.*` file on the remote host.
Docker login uses a separate temporary configuration. No credentials belong in
the image, repository or command arguments.

On first use the script installs Ubuntu's `docker.io` if needed and starts the
daemon. Docker, pulled images and extracted versions stay on the host.
The daemon needs direct access to ACR. Cloning dotfiles still needs network access.
Older bundles without plugins use the original online installers. The default SSH proxy only applies to the shell.

The installer locks `~/tmp/dotfiles/.local/prebuilt`, reuses directories keyed by
image ID and switches `current` after validation. Each version has its own mise
data directory. A failed pull or verification stops setup and preserves the
previous selection. Omit `--prebuilt` or use `--no-prebuilt` to skip downloading.
Already activated tools remain available to `non_intrusive_shell`.

During setup, Neovim checks that mise and the Python and Node.js executables
resolve to the activated bundle. A mismatch stops setup before any runtime
downloads. Images missing the required Zsh modules must be rebuilt.

## Local checks

Run `bash docker/prebuilt/test-ssh.sh` on macOS or Ubuntu and
`bash docker/prebuilt/test-install.sh` on Ubuntu. Both use fake credentials
and stub external operations. The Actions workflow also tests real binaries
and runs `test-shell.sh` with networking disabled after relocating the bundle.
It starts the configured Zsh, Neovim and a private tmux server, checks plugin
functions, Python integration, key bindings and the status line, and runs jq.
The test uses a temporary home and skips the optional system clipboard package.
