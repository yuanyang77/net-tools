# 🛠 Net-Tools

容器内网络检测工具镜像，基于 Alpine 3.19，仅保留连通性、DNS、HTTP、带宽测试和抓包工具，不额外集成 TLS、防火墙或进程诊断工具。

## 包含工具

| 分类 | 工具 |
|---|---|
| 基础网络 | `curl`, `wget`, `ping`, `dig`, `nslookup`, `traceroute`, `ss`, `netstat` |
| 连通性 & 性能 | `telnet` (inetutils-telnet), `mtr`, `iperf3`, `nmap`, `fping`, `tcping` |
| HTTP & API | `httpie`, `ab` (apache2-utils) |
| DNS & 域名 | `whois` |
| 抓包 & 流量 | `tcpdump`, `tshark` |
| TCP/UDP 调试 | `socat`, `netcat` |

保留 `bash`、`jq` 作为辅助工具；`curl` 等工具所需的加密依赖库仍会随包安装，但不单独安装 `openssl` 命令行工具。

Alpine 3.19 已结束常规支持，生产使用前建议单独验证并升级到受支持的版本。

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
# 加入指定容器的网络
docker run -it --rm --net=container:<container_name> net-tools
```

## Kubernetes 部署

部署文件：[k8s/deployment.yaml](k8s/deployment.yaml)。默认启动一个常驻的诊断 Pod，通过 `kubectl exec` 使用，不创建 Service、不自动运行压测或抓包。

### 准备镜像

```bash
# 替换为实际仓库和版本；构建平台需与目标节点架构一致。
IMAGE=registry.example.com/your-team/net-tools:v1
docker build -t "$IMAGE" .
docker push "$IMAGE"
```

将 YAML 中的 `image` 替换为上述镜像地址。私有仓库需配置同命名空间的 `imagePullSecrets`。本地 kind/minikube 集群也可以导入镜像，保留 `imagePullPolicy: IfNotPresent`；仅在宿主机执行 `docker build` 不保证集群节点能找到镜像。

### 部署和进入容器

```bash
# 可将 default 替换为已存在且允许诊断权限的命名空间。
kubectl apply -n default -f k8s/deployment.yaml
kubectl rollout status -n default deployment/net-tools --timeout=120s
kubectl exec -n default -it deployment/net-tools -- /bin/bash
```

在容器内执行：

```bash
# 集群 DNS；集群域不是 cluster.local 时需替换。
dig kubernetes.default.svc.cluster.local

# TCP 连通性；替换为实际 Service DNS 和端口。
tcping my-service.my-namespace.svc.cluster.local 8080
telnet my-service.my-namespace.svc.cluster.local 8080
# telnet 连接后按 Ctrl+]，再输入 quit 退出。

# HTTP 连通性；替换为实际测试服务。
curl -I --connect-timeout 5 --max-time 10 http://my-service.my-namespace.svc.cluster.local:8080/

# 抓取当前 Pod 的 DNS 流量；另开终端执行 dig 产生请求。
# -p 禁用混杂模式，-Z root 避免在已移除 SETUID/SETGID 权限时切换用户。
# 抓够 100 个包后结束，也可 Ctrl-C 停止。
tcpdump -i any -p -Z root -nn -c 100 -w /captures/dns.pcap 'port 53'
```

复制抓包结果并清理（在本机执行）：

```bash
POD=$(kubectl get pod -n default -l app.kubernetes.io/name=net-tools -o jsonpath='{.items[0].metadata.name}')
kubectl cp -n default "$POD":/captures/dns.pcap ./dns.pcap
kubectl delete -n default -f k8s/deployment.yaml
```

### 权限和诊断范围

- 默认使用独立 Pod 网络，只能抓取该 Pod 可见的流量，不能直接抓其他业务 Pod 的流量；需要复现业务 Pod 的 NetworkPolicy、Sidecar 或 DNS 配置时，应在目标 Pod 的网络命名空间内诊断。
- 默认以 root 运行，移除全部 capabilities 后仅添加 `NET_RAW`，用于原始套接字及抓包；未开启 `privileged`，不挂载 ServiceAccount Token。此配置不满足 Pod Security `baseline` / `restricted`，需要管理员授权的诊断命名空间或豁免策略。
- 默认 CPU 上限为 1 核、内存上限为 512Mi；压测和大流量抓包前按需调整，避免容器限额影响结果。
- `/captures` 使用 512Mi 的 `emptyDir`，Pod 删除或重建后数据丢失，重要抓包需及时导出。

## License

MIT
