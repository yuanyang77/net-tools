# 🛠 Net-Tools

轻量级网络诊断工具 Docker 镜像，基于 Alpine 3.19，集成了常用的网络测试与调试工具。

## 包含工具

| 分类 | 工具 |
|---|---|
| 基础网络 | `curl`, `wget`, `ping`, `dig`, `nslookup`, `traceroute`, `ss`, `netstat` |
| 连通性 & 性能 | `mtr`, `iperf3`, `nmap`, `fping`, `tcping` |
| HTTP & API | `httpie`, `ab` (apache2-utils) |
| 抓包 & 流量 | `tcpdump`, `tshark` |
| TLS/SSL | `openssl` |
| 网络调试 | `socat`, `netcat`, `ethtool`, `strace` |
| 进程 & 文件描述符 | `procps` (`ps`), `lsof` |

## 快速使用

### 构建镜像

```bash
docker build -t net-tools .
```

### 运行容器

```bash
# 交互式
docker run -it --rm net-tools

# 直接执行命令
docker run --rm net-tools curl -I https://example.com
docker run --rm net-tools ping -c 4 8.8.8.8
docker run --rm net-tools dig google.com
docker run --rm net-tools tcping google.com 443
docker run --rm net-tools mtr --report 8.8.8.8
```

### 加入目标网络进行诊断

```bash
# 使用 host 网络模式
docker run -it --rm --net=host net-tools

# 加入指定容器的网络
docker run -it --rm --net=container:<container_name> net-tools
```

## License

MIT
