FROM chinachu/mirakurun

# ビルド環境構築
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget \
    git \
    autoconf \
    automake \
    curl \
    && rm -rf /var/lib/apt/lists/*

# libaribb25のインストール
WORKDIR /tmp
RUN wget -nv https://github.com/tsukumijima/libaribb25/releases/download/v0.2.9/libaribb25_0.2.9_amd64.deb && \
    apt-get install -y --no-install-recommends ./libaribb25_0.2.9_amd64.deb && \
    rm ./libaribb25_0.2.9_amd64.deb

# recisdbのインストール
WORKDIR /tmp
RUN wget -nv https://github.com/kazuki0824/recisdb-rs/releases/download/1.2.3/recisdb_1.2.3-1_amd64.deb && \
    apt-get install -y --no-install-recommends ./recisdb_1.2.3-1_amd64.deb && \
    rm ./recisdb_1.2.3-1_amd64.deb

# recpt1のインストール
WORKDIR /tmp
RUN git clone --depth=1 https://github.com/stz2012/recpt1.git
WORKDIR /tmp/recpt1/recpt1
RUN ./autogen.sh && \
    ./configure && \
    make -j "$(nproc)" && \
    make install && \
    make clean

# healthcheckスクリプトの配置
COPY healthcheck.sh /usr/local/bin/healthcheck.sh
RUN chmod +x /usr/local/bin/healthcheck.sh

WORKDIR /app
