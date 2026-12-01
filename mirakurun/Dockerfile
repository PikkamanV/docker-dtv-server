FROM chinachu/mirakurun:4.3.0

# ビルド環境構築
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget \
    git \
    autoconf \
    automake \
    curl \
    && rm -rf /var/lib/apt/lists/*

# recisdbのインストール
WORKDIR /tmp
RUN wget -nv https://github.com/kazuki0824/recisdb-rs/releases/download/1.3.2/recisdb_1.3.2-1_amd64.deb && \
    apt-get install -y --no-install-recommends ./recisdb_1.3.2-1_amd64.deb && \
    rm ./recisdb_1.3.2-1_amd64.deb

# healthcheckスクリプトの配置
COPY healthcheck.sh /usr/local/bin/healthcheck.sh
RUN chmod +x /usr/local/bin/healthcheck.sh

WORKDIR /app
