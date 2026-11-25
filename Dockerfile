# 单独编译 tcping，最终镜像不包含 Go 和构建依赖。
FROM --platform=$BUILDPLATFORM golang:1.26-alpine AS tcping-builder
ARG TARGETOS
ARG TARGETARCH
WORKDIR /src
RUN go mod init net-tools-tcping \
    && go get github.com/cloverstd/tcping@v0.1.1 \
    && CGO_ENABLED=0 GOOS=${TARGETOS} GOARCH=${TARGETARCH} \
        go build -o /out/tcping github.com/cloverstd/tcping

# Debian 12 提供完整功能版的 netstat/telnet/wget（Alpine 为 busybox 精简版），apt 源原生支持 amd64/arm64。
FROM debian:bookworm-slim

LABEL maintainer="yanyuan"
LABEL description="Network diagnostic tools container"

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates \
    bash \
    jq \
    # 基础网络工具
    curl \
    wget \
    iputils-ping \
    dnsutils \
    traceroute \
    net-tools \
    # TCP/UDP 连通性测试
    inetutils-telnet \
    netcat-openbsd \
    # TLS 排障
    openssl \
    # 路径质量
    mtr-tiny \
    # 抓包
    tcpdump \
    && rm -rf /var/lib/apt/lists/*

COPY --from=tcping-builder /out/tcping /usr/local/bin/tcping

# 验证保留的工具存在、删除的工具不存在。
RUN set -eu; \
    for tool in bash jq curl wget ping dig nslookup traceroute netstat ifconfig route \
        telnet nc openssl mtr tcpdump tcping; do \
        command -v "$tool"; \
    done; \
    curl --version; \
    openssl version; \
    for tool in mysql mariadb http ab whois tshark socat nmap iperf3 fping ss ip; do \
        if command -v "$tool"; then exit 1; fi; \
    done

WORKDIR /root

CMD ["/bin/bash"]
