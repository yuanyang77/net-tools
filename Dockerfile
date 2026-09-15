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
    iproute2-minimal \
    iproute2-ss \
    net-tools \
    bash \
    jq \
    # 连通性 & 性能测试
    mtr \
    iperf3 \
    nmap \
    fping \
    inetutils-telnet \
    # HTTP & API 调试
    httpie \
    apache2-utils \
    # DNS & 域名
    whois \
    # 抓包 & 流量分析
    tcpdump \
    tshark \
    # 网络调试工具
    socat \
    netcat-openbsd \
    && rm -rf /var/cache/apk/*

# tcping: 安装 Go 编写的 tcping 工具
RUN apk add --no-cache go git \
    && go install github.com/cloverstd/tcping@latest \
    && cp /root/go/bin/tcping /usr/local/bin/tcping \
    && apk del go git \
    && rm -rf /root/go /root/.cache /tmp/*

# 验证关键工具
RUN set -eu; \
    for tool in bash jq curl wget ping dig nslookup traceroute ip ss netstat \
        mtr iperf3 nmap fping telnet tcping http ab whois tcpdump tshark socat nc; do \
        command -v "$tool"; \
    done; \
    curl --version; \
    iperf3 --version

WORKDIR /root

CMD ["/bin/bash"]
