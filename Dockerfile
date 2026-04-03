FROM node:24-bullseye

RUN apt-get update && apt-get install -yq --no-install-recommends \
        build-essential \
        curl \
        expat \
        autoconf \
        bash \
        libkrb5-dev \
        libcairo2-dev \
        git \
        libgconf-2-4 \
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


RUN \
        DIR=/tmp/libraw && \
        mkdir -p ${DIR} && \
        cd ${DIR} && \
        curl -o LibRaw-0.21.2.tar.gz https://www.libraw.org/data/LibRaw-0.21.2.tar.gz && \
        tar xzvf LibRaw-0.21.2.tar.gz && \
        cd LibRaw-0.21.2 && \
        autoreconf -fiv && \
        ./configure --prefix=/usr    \
        --enable-jpeg    \
        --enable-jasper  \
        --enable-lcms    \
        --disable-static \
        --docdir=/usr/share/doc/libraw-0.21.2 && \
        make && \
        make install && \
        ldconfig && \
        rm -rf ${DIR}
