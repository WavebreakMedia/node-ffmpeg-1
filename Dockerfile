FROM node:24-trixie

RUN apt-get update && apt-get install -yq --no-install-recommends \
    build-essential \
    curl \
    expat \
    autoconf \
    bash \
    libkrb5-dev \
    libcairo2-dev \
    git \
    apt-transport-https \
    wget \
    gnupg \
    ffmpeg \
    webp

# Download and extract ImageMagick to a fixed directory name.
# Pinned release from GitHub: imagemagick.org/archive no longer serves the
# unversioned ImageMagick.tar.xz (the site moved to GitHub Pages and the URL 404s).
ARG IMAGEMAGICK_VERSION=7.1.2-29
RUN wget https://github.com/ImageMagick/ImageMagick/releases/download/${IMAGEMAGICK_VERSION}/ImageMagick-${IMAGEMAGICK_VERSION}.tar.xz && \
    mkdir ImageMagick && \
    tar --strip-components=1 -C ImageMagick -axvf ImageMagick-${IMAGEMAGICK_VERSION}.tar.xz && \
    rm ImageMagick-${IMAGEMAGICK_VERSION}.tar.xz

WORKDIR /ImageMagick
RUN ./configure --with-modules && \
    make install && \
    ldconfig /usr/local/lib
WORKDIR /

# Download and extract GraphicsMagick to a fixed directory name.
# Pinned release from SourceForge: the ftp.icm.edu.pl mirror's
# GraphicsMagick-LATEST.tar.gz has been frozen at a Dec-2020 snapshot.
# -O is required because SourceForge redirects to a mirror URL with query params.
ARG GRAPHICSMAGICK_VERSION=1.3.48
RUN wget -O GraphicsMagick-${GRAPHICSMAGICK_VERSION}.tar.xz \
        "https://downloads.sourceforge.net/graphicsmagick/GraphicsMagick-${GRAPHICSMAGICK_VERSION}.tar.xz" && \
    mkdir GraphicsMagick && \
    tar --strip-components=1 -C GraphicsMagick -axvf GraphicsMagick-${GRAPHICSMAGICK_VERSION}.tar.xz && \
    rm GraphicsMagick-${GRAPHICSMAGICK_VERSION}.tar.xz

WORKDIR /GraphicsMagick
RUN ./configure && \
    make install
WORKDIR /


# Pinned LibRaw 0.22.2 (upgraded from 0.21.2).
# Why: the 0.21.x crx (CR3) decoder has a nondeterministic memory fault (SIGBUS "Bus
# error") on ~59% of decode attempts for the raw files ingested since Jul-2026, and
# 0.22.x adds native Canon R5 Mark II / R5 C support plus hardened crx size math
# (64-bit allocation sizes, overflow guards, max_raw_memory_mb cap).
# Note: 0.22.2's soname is libraw.so.25, so the Debian libraw23t64 (.so.23) that apt
# pulls in can no longer shadow this build at runtime (which is what happened with
# 0.21.2 vs Debian's 0.21.4 — same .so.23 soname, multiarch dir won).
# --enable-jasper dropped: 0.22 removed the RED/old-videocam support that used JasPer.
RUN \
    DIR=/tmp/libraw && \
    mkdir -p ${DIR} && \
    cd ${DIR} && \
    curl -o LibRaw-0.22.2.tar.gz https://www.libraw.org/data/LibRaw-0.22.2.tar.gz && \
    tar xzvf LibRaw-0.22.2.tar.gz && \
    cd LibRaw-0.22.2 && \
    autoreconf -fiv && \
    ./configure --prefix=/usr    \
    --enable-jpeg    \
    --enable-lcms    \
    --disable-static \
    --docdir=/usr/share/doc/libraw-0.22.2 && \
    make && \
    make install && \
    ldconfig && \
    rm -rf ${DIR} && \
    simple_dcraw 2>&1 | head -1
