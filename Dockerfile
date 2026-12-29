# Find eligible builder and runner images on Docker Hub. We use Ubuntu/Debian
# instead of Alpine to avoid DNS resolution issues in production.
#
# https://hub.docker.com/r/hexpm/elixir/tags?page=1&name=ubuntu
# https://hub.docker.com/_/ubuntu?tab=tags
#
# This file is based on these images:
#
#   - https://hub.docker.com/r/hexpm/elixir/tags - for the build image
#   - https://hub.docker.com/_/debian?tab=tags&page=1&name=bullseye-20240701-slim - for the release image
#   - https://pkgs.org/ - resource for finding needed packages
#   - Ex: hexpm/elixir:1.17.2-erlang-27.0.1-debian-bullseye-20240701-slim
#
ARG ELIXIR_VERSION=1.20.5
ARG OTP_VERSION=29.2.1
ARG DEBIAN_VERSION=trixie-20261218-slim

ARG BUILDER_IMAGE="hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"
ARG RUNNER_IMAGE="debian:${DEBIAN_VERSION}"

# Node.js for the asset build (npm ci). Debian's nodejs package is too old
# for some dev dependencies, so it is copied from the official image, on the
# same Debian release as the builder. Keep the major in step with the js-test
# and js-lint jobs and Dockerfile.ci.wallaby.
ARG NODE_IMAGE="node:26-trixie-slim"

FROM ${NODE_IMAGE} AS node

FROM ${BUILDER_IMAGE} AS builder

# install build dependencies
RUN apt-get update -y && apt-get install -y build-essential git curl xz-utils \
    && apt-get clean && rm -rf /var/lib/apt/lists/

COPY --from=node /usr/local/bin/node /usr/local/bin/
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm && \
    ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx && \
    node --version && npm --version

# Zig for dependencies with Zigler NIFs. Zigler does not download it while
# compiling; it finds it on PATH.
ARG ZIG_VERSION=0.16.0
RUN case "$(uname -m)" in \
      x86_64) zig_arch=x86_64 zig_sha=70e49664a74374b48b51e6f3fdfbf437f6395d42509050588bd49abe52ba3d00 ;; \
      aarch64) zig_arch=aarch64 zig_sha=ea4b09bfb22ec6f6c6ceac57ab63efb6b46e17ab08d21f69f3a48b38e1534f17 ;; \
      *) echo "no Zig build for $(uname -m)" >&2; exit 1 ;; \
    esac && \
    curl -fsSL -o /tmp/zig.tar.xz \
      "https://ziglang.org/download/${ZIG_VERSION}/zig-${zig_arch}-linux-${ZIG_VERSION}.tar.xz" && \
    echo "${zig_sha}  /tmp/zig.tar.xz" | sha256sum -c - && \
    mkdir -p /opt/zig && tar -xJf /tmp/zig.tar.xz -C /opt/zig --strip-components=1 && \
    rm /tmp/zig.tar.xz
ENV PATH="/opt/zig:${PATH}"

# prepare build dir
WORKDIR /app

# install hex + rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# set build ENV
ENV MIX_ENV="prod"

# install mix dependencies
COPY mix.exs mix.lock ./
COPY mix_tasks mix_tasks
COPY lib/plugins lib/plugins
RUN mix deps.get --only $MIX_ENV --check-locked
RUN mkdir config

# copy compile-time config files before we compile dependencies
# to ensure any relevant config change will trigger the dependencies
# to be re-compiled.
COPY config/config.exs config/${MIX_ENV}.exs config/
COPY config/overlay/runtime.exs.EMPTY config/overlay/runtime.exs

RUN mix deps.compile

# Zigler builds NIFs for the build machine's CPU, which can crash with SIGILL on
# a server without the same extensions. Dependencies listed here are rebuilt for
# the baseline CPU of the architecture.
ARG BASELINE_NIF_DEPS=""
RUN for dep in ${BASELINE_NIF_DEPS}; do \
      TARGET_ARCH="$(uname -m)" TARGET_OS=linux TARGET_ABI=gnu \
        mix deps.compile "${dep}" --force || exit 1; \
    done

COPY priv priv

COPY guides guides

COPY lib lib

COPY assets assets
RUN mkdir -p priv/static/assets

# Compile the release
RUN mix compile

# compile assets
RUN mix assets.deploy

# Changes to config/runtime.exs don't require recompiling the code
COPY config/runtime.exs config/

COPY rel rel
RUN mix release


# start a new build stage so that the final image will only contain
# the compiled release and other runtime necessities
FROM ${RUNNER_IMAGE}

RUN apt-get update -y && \
  apt-get install -y libstdc++6 openssl libncurses6 locales ca-certificates \
  && apt-get clean && rm -f /var/lib/apt/lists/*_*

# Set the locale
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

WORKDIR "/app"
RUN chown nobody /app
RUN mkdir -p /priv/static/uploads && chown -R nobody:root /priv/static/uploads

# set runner ENV
ENV MIX_ENV="prod"

# Only copy the final release from the build stage
COPY --from=builder --chown=nobody:root /app/_build/${MIX_ENV}/rel/case_manager ./

USER nobody

# Set late: the commit changes every build and would otherwise invalidate the
# cache for every layer after it
ARG COMMIT
ENV APP_REVISION=$COMMIT

# If using an environment that doesn't automatically reap zombie processes, it is
# advised to add an init process such as tini via `apt-get install`
# above and adding an entrypoint. See https://github.com/krallin/tini for details
# ENTRYPOINT ["/tini", "--"]

CMD ["sh", "-c", "/app/bin/migrate && /app/bin/server"]
