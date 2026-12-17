FROM ubuntu:22.04 AS builder
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates curl xz-utils build-essential bison pkg-config libevent-dev libncurses-dev zsh-static zsh-common
WORKDIR /src
COPY scripts/install/mise scripts/install/uv scripts/install/nvim scripts/install/fd scripts/install/rg scripts/install/tmux install/
COPY tool-versions docker/prebuilt/build.sh ./
RUN bash build.sh

FROM scratch
COPY --from=builder /bundle/bin /bundle/bin
COPY --from=builder /bundle/functions /bundle/functions
COPY --from=builder /bundle/nvim /bundle/nvim
COPY --from=builder /bundle/node /bundle/node
COPY --from=builder /bundle/python /bundle/python
COPY --from=builder /bundle/tool-versions /bundle/tool-versions
CMD ["/bundle/bin/mise", "--version"]
