FROM alpine:3.19

LABEL maintainer="yanyuan"
LABEL description="Network diagnostic tools container"

RUN apk update && apk add --no-cache \
    # 基础网络工具
    curl \
    wget \
    iputils \
    bind-tools \
    traceroute \
    iproute2 \
    net-tools \
    bash \
    jq \
    # 连通性 & 性能测试
    mtr \
    iperf3 \
    nmap \
    nmap-scripts \
    fping \
    # HTTP & API 调试
    httpie \
    apache2-utils \
    # DNS & 域名
    whois \
    # 抓包 & 流量分析
    tcpdump \
    tshark \
    # TLS/SSL
    openssl \
    # 网络调试工具
    socat \
    netcat-openbsd \
    ethtool \
    strace \
    # 进程 & 文件描述符
    procps \
    lsof \
    && rm -rf /var/cache/apk/*

# tcping: 安装 Go 编写的 tcping 工具
RUN apk add --no-cache go git \
    && go install github.com/cloverstd/tcping@latest \
    && cp /root/go/bin/tcping /usr/local/bin/tcping \
    && apk del go git \
    && rm -rf /root/go /root/.cache /tmp/*

# 验证关键工具
RUN echo "=== Verifying installed tools ===" && \
    curl --version | head -1 && \
    wget --version | head -1 && \
    ping -V 2>&1 | head -1 && \
    tcping --version 2>&1 | head -1 || true && \
    dig -v 2>&1 | head -1 && \
    nslookup -version 2>&1 | head -1 || true && \
    traceroute --version 2>&1 | head -1 || true && \
    ss --version 2>&1 | head -1 || true && \
    netstat --version 2>&1 | head -1 || true && \
    mtr --version 2>&1 | head -1 && \
    iperf3 --version 2>&1 | head -1 && \
    nmap --version 2>&1 | head -1 && \
    tcpdump --version 2>&1 | head -1 || true && \
    tshark --version 2>&1 | head -1 || true && \
    openssl version && \
    socat -V | head -2 && \
    ps --version 2>&1 | head -1 || true && \
    lsof -v 2>&1 | head -2 || true && \
    echo "=== All tools verified ==="

WORKDIR /root

CMD ["/bin/bash"]
