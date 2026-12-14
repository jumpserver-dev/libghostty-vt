FROM debian:trixie AS build

ARG TARGETARCH
ARG ZIG_VERSION=0.17.1
ENV VT_RELEASE_COMMIT=58deb5fb92503433c9da25047f9e7932b0ef1a2c
ARG GHOSTTY_COMMIT=${VT_RELEASE_COMMIT}

# GitHub commit archives lack the vt-1.1.0 tag. Restore the release version
# only for that commit, leaving custom builds to use their own version.
RUN set -ex \
    && case "${TARGETARCH}" in \
        amd64) ZIG_ARCH=x86_64 ;; \
        arm64) ZIG_ARCH=aarch64 ;; \
        *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac \
    && apt-get update \
    && apt-get install -y --no-install-recommends build-essential ca-certificates pkg-config wget xz-utils \
    && wget -O /tmp/zig.tar.xz "https://ziglang.org/download/${ZIG_VERSION}/zig-${ZIG_ARCH}-linux-${ZIG_VERSION}.tar.xz" \
    && tar -xf /tmp/zig.tar.xz -C /opt \
    && mv "/opt/zig-${ZIG_ARCH}-linux-${ZIG_VERSION}" /opt/zig \
    && wget -O /tmp/ghostty.tar.gz "https://github.com/ghostty-org/ghostty/archive/${GHOSTTY_COMMIT}.tar.gz" \
    && tar -xf /tmp/ghostty.tar.gz -C /tmp \
    && cd "/tmp/ghostty-${GHOSTTY_COMMIT}" \
    && if [ "${GHOSTTY_COMMIT}" = "${VT_RELEASE_COMMIT}" ]; then echo 1.1.0 > LIB_VERSION; fi \
    && /opt/zig/zig build -j2 --maxrss 2147483648 \
        -Demit-lib-vt -Doptimize=ReleaseFast -Dcpu=baseline --prefix /opt/libghostty-vt \
    && if [ -f LIB_VERSION ]; then \
        PKG_CONFIG_PATH=/opt/libghostty-vt/lib/pkgconfig \
            pkg-config --exact-version="$(cat LIB_VERSION)" libghostty-vt libghostty-vt-static; \
    fi \
    && rm -rf /opt/zig /tmp/zig.tar.xz /tmp/ghostty.tar.gz "/tmp/ghostty-${GHOSTTY_COMMIT}" \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

FROM debian:trixie

LABEL org.opencontainers.image.source=https://github.com/jumpserver-dev/libghostty-vt
LABEL org.opencontainers.image.description="Prebuilt libghostty-vt for JumpServer"

COPY --from=build /opt/libghostty-vt /opt/libghostty-vt

ENV PKG_CONFIG_PATH=/opt/libghostty-vt/lib/pkgconfig
