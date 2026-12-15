FROM node:26-trixie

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
    webp

# FFmpeg 9.1, compiled from the official release (pinned by checksum).
# Why not apt: Debian trixie ships FFmpeg 7.1, which has no Apple ProRes RAW decoder. 8.x has
# one, but it outputs un-linearized sensor data; only 9.0+ decodes ProRes RAW to linear light.
# It installs to /usr/local (ffmpeg, ffprobe) and replaces the apt package: there is one FFmpeg
# in this image. The -dev packages below are the external codecs/filters it is built with, and
# they also bring the runtime libraries ffmpeg links to.
# To upgrade: change FFMPEG_VERSION and FFMPEG_SHA256 (sha256 of ffmpeg-<version>.tar.xz from
# https://ffmpeg.org/releases/).
ARG FFMPEG_VERSION=9.1
ARG FFMPEG_SHA256=1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433
RUN apt-get update && apt-get install -yq --no-install-recommends \
    nasm \
    pkg-config \
    libx264-dev \
    libx265-dev \
    libvpx-dev \
    libaom-dev \
    libsvtav1enc-dev \
    libdav1d-dev \
    libwebp-dev \
    libopenjp2-7-dev \
    libmp3lame-dev \
    libopus-dev \
    libvorbis-dev \
    libtheora-dev \
    libsoxr-dev \
    libfreetype-dev \
    libfontconfig-dev \
    libfribidi-dev \
    libharfbuzz-dev \
    libass-dev \
    libzimg-dev \
    libxml2-dev \
    libgnutls28-dev && \
    DIR=/tmp/ffmpeg && \
    mkdir -p ${DIR} && \
    cd ${DIR} && \
    curl -fsSLO https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz && \
    echo "${FFMPEG_SHA256}  ffmpeg-${FFMPEG_VERSION}.tar.xz" | sha256sum -c - && \
    tar xJf ffmpeg-${FFMPEG_VERSION}.tar.xz && \
    cd ffmpeg-${FFMPEG_VERSION} && \
    # Patch: accept ProRes RAW frames stored in padded samples. Some cameras (DJI Ronin 4D) pad \
    # every frame to a 512-byte boundary, so the size written in the frame is smaller than the \
    # MOV sample that holds it. FFmpeg 9.1 requires the two to be equal: its parser drops every \
    # other frame (1 of 522 frames read from such a clip) and its decoder rejects them. Both \
    # checks become "the frame must fit in the packet". Each grep fails the build if a new \
    # FFmpeg version no longer has the line, so the patch can never silently stop applying. \
    grep -qF 'if (bytestream2_get_be32(&gb) != buf_size) /* Packet size */' libavcodec/prores_raw_parser.c && \
    sed -i 's|if (bytestream2_get_be32(&gb) != buf_size) /\* Packet size \*/|if (bytestream2_get_be32(\&gb) > buf_size) /* Packet size (the sample can be padded) */|' libavcodec/prores_raw_parser.c && \
    grep -qF 'if (bytestream2_get_be32(&gb) > buf_size)' libavcodec/prores_raw_parser.c && \
    grep -qF 'if (bytestream2_get_be32(&gb) != avpkt->size)' libavcodec/prores_raw.c && \
    sed -i 's|if (bytestream2_get_be32(&gb) != avpkt->size)|if (bytestream2_get_be32(\&gb) > avpkt->size)|' libavcodec/prores_raw.c && \
    grep -qF 'if (bytestream2_get_be32(&gb) > avpkt->size)' libavcodec/prores_raw.c && \
    ./configure --prefix=/usr/local \
    --enable-gpl \
    --enable-version3 \
    --disable-debug \
    --disable-doc \
    --disable-ffplay \
    --enable-gnutls \
    --enable-libx264 \
    --enable-libx265 \
    --enable-libvpx \
    --enable-libaom \
    --enable-libsvtav1 \
    --enable-libdav1d \
    --enable-libwebp \
    --enable-libopenjpeg \
    --enable-libmp3lame \
    --enable-libopus \
    --enable-libvorbis \
    --enable-libtheora \
    --enable-libsoxr \
    --enable-libfreetype \
    --enable-libfontconfig \
    --enable-libfribidi \
    --enable-libharfbuzz \
    --enable-libass \
    --enable-libzimg \
    --enable-libxml2 && \
    make -j"$(nproc)" && \
    make install && \
    ldconfig && \
    cd / && \
    rm -rf ${DIR} && \
    # fail the build, not a conversion, when the version or a codec the services rely on is missing
    ffmpeg -hide_banner -version | head -1 | grep -F "ffmpeg version ${FFMPEG_VERSION} " && \
    ffprobe -hide_banner -version | head -1 && \
    for encoder in libx264 libx265 libvpx libvpx-vp9 libwebp prores_ks aac libmp3lame libopus; do \
      ffmpeg -hide_banner -encoders | grep -qE "^ [A-Z.]{6} ${encoder} " || { echo "ERROR: ffmpeg encoder missing: ${encoder}" >&2; exit 1; }; \
    done && \
    for decoder in prores_raw prores h264 hevc vp9 libdav1d; do \
      ffmpeg -hide_banner -decoders | grep -qE "^ [A-Z.]{6} ${decoder} " || { echo "ERROR: ffmpeg decoder missing: ${decoder}" >&2; exit 1; }; \
    done && \
    for filter in overlay scale zscale drawtext colorchannelmixer; do \
      ffmpeg -hide_banner -filters | grep -qE "^ [A-Z.|]{2,3} +${filter} " || { echo "ERROR: ffmpeg filter missing: ${filter}" >&2; exit 1; }; \
    done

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
