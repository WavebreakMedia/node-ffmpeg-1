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

# Download and extract ImageMagick to a fixed directory name
RUN wget https://imagemagick.org/archive/ImageMagick.tar.xz && \
    mkdir ImageMagick && \
    tar --strip-components=1 -C ImageMagick -axvf ImageMagick.tar.xz && \
    rm ImageMagick.tar.xz

WORKDIR /ImageMagick
RUN ./configure --with-modules && \
    make install && \
    ldconfig /usr/local/lib
WORKDIR /

# Download and extract GraphicsMagick to a fixed directory name
RUN wget ftp://ftp.icm.edu.pl/pub/unix/graphics/GraphicsMagick/GraphicsMagick-LATEST.tar.gz && \
    mkdir GraphicsMagick && \
    tar --strip-components=1 -C GraphicsMagick -xzvf GraphicsMagick-LATEST.tar.gz && \
    rm GraphicsMagick-LATEST.tar.gz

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
