# 🛠 Net-Tools

容器内基础网络连通性检测工具镜像，基于 Debian 12（bookworm-slim），覆盖 ICMP、DNS、TCP/UDP 端口、HTTP(S)、TLS 握手、路径质量与抓包；不含数据库客户端、压测或端口扫描工具。

## 包含工具

| 分类 | 工具 |
|---|---|
| ICMP | `ping` |
| DNS | `dig`, `nslookup`；`getent` 由基础镜像自带 |
| TCP/UDP 端口 | `nc`, `telnet`, `tcping` |
| HTTP & API | `curl`, `wget` |
| TLS | `openssl` |
| 路径 & 质量 | `traceroute`, `mtr` |
| 本地连接 | `netstat`, `ifconfig`, `route` |
| 抓包 | `tcpdump` |
| 辅助 | `bash`, `jq` |

`ca-certificates` 支撑 HTTPS 证书校验；`tcping` 在构建阶段用 Go 交叉编译，amd64/arm64 镜像均可用。

## 快速使用

### 构建镜像

```bash
docker build -t net-tools .
```

需要其他架构时加 `--platform`（如 `linux/arm64`）交叉构建。K8s 中应使用推送到自己仓库的完整镜像地址，或事先将此自建镜像导入节点。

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
docker run --rm net-tools openssl s_client -connect example.com:443 -brief </dev/null
```

### 加入目标网络进行诊断

```bash
# 加入指定容器的网络
docker run -it --rm --net=container:<container_name> net-tools
```

## Kubernetes 部署

提供两种部署方式，按需选择；均通过 `kubectl exec` 使用，不创建 Service、不自动运行抓包。

- [Deployment](deployment.yaml)：常驻诊断 Pod。
- [Job](k8s/job.yaml)：手动部署后只运行一次，最长保留 2 小时，结束后自动清理 Job 和 Pod，不会再次启动。

### 准备镜像

```bash
# 替换为实际仓库和新版本标签；镜像支持 amd64/arm64。
IMAGE=registry.example.com/your-team/net-tools:v1
docker build -t "$IMAGE" .
docker push "$IMAGE"
```

将 YAML 中的 `image` 替换为上述镜像地址。私有仓库需配置同命名空间的 `imagePullSecrets`。本地 kind/minikube 集群也可以导入镜像，保留 `imagePullPolicy: IfNotPresent`；仅在宿主机执行 `docker build` 不保证集群节点能找到镜像。

### 部署和进入容器

```bash
# 可将 default 替换为已存在且允许诊断权限的命名空间。
kubectl apply -n default -f deployment.yaml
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

# 应用进程实际使用的解析路径（走 resolv.conf 的 search 域与 ndots），与 dig 直查互补。
getent hosts my-service.my-namespace.svc.cluster.local

# TLS 握手与证书链；-servername 按 SNI 替换。
openssl s_client -connect my-service.my-namespace.svc.cluster.local:443 \
    -servername my-service </dev/null

# UDP 对测：对端 Pod（可用另一个 net-tools Pod）先监听，本端发送。
# 对端执行：nc -ul 9999
nc -u <对端 Pod IP> 9999

# 抓取当前 Pod 的 DNS 流量；另开终端执行 dig 产生请求。
# -p 禁用混杂模式，-Z root 避免在已移除 SETUID/SETGID 权限时切换用户。
# 抓够 100 个包后结束，也可 Ctrl-C 停止。
tcpdump -i any -p -Z root -nn -c 100 -w /captures/dns.pcap 'port 53'
```

复制抓包结果并清理（在本机执行）：

```bash
POD=$(kubectl get pod -n default -l app.kubernetes.io/name=net-tools -o jsonpath='{.items[0].metadata.name}')
kubectl cp -n default "$POD":/captures/dns.pcap ./dns.pcap
kubectl delete -n default -f deployment.yaml
```

### 一次性 Job（保留 2 小时）

使用 [k8s/job.yaml](k8s/job.yaml)，部署后立即创建诊断 Pod，最长 2 小时后自动销毁；没有周期调度，下次需要时重新执行同一条部署命令。镜像和权限与 Deployment 保持一致，两种方式独立。

```bash
kubectl apply -n default -f k8s/job.yaml
kubectl exec -n default -it --pod-running-timeout=120s job/net-tools -- /bin/bash
```

- `activeDeadlineSeconds: 7200`：从 Job 开始计时，包含调度和镜像拉取时间；到期终止任务，容器脚本也会在运行 2 小时后退出。到达期限可能标记为 `DeadlineExceeded`，这是预期的限时终止。
- `ttlSecondsAfterFinished: 0`：任务结束后由集群 TTL 控制器异步删除 Job 和 Pod，不是结束后再保留 2 小时；终止宽限期为 10 秒，实际删除存在控制器延迟。
- `restartPolicy: Never`、`backoffLimit: 0`：退出或失败后不重启、不重试。Job 删除后不会自动重建，也不要将其交由自动同步的 GitOps 控制器反复部署。
- 下次使用时，确认旧 Job 已清理，再执行 `kubectl apply -n default -f k8s/job.yaml`。运行期间重复 apply 不会重置计时。
- `/captures` 中的抓包随 Pod 一起删除，需要保留时在到期前导出：

```bash
POD=$(kubectl get pod -n default -l job-name=net-tools -o jsonpath='{.items[0].metadata.name}')
kubectl cp -n default "$POD":/captures/dns.pcap ./dns.pcap
```

提前结束：

```bash
kubectl delete -n default -f k8s/job.yaml
```

如果此前已部署旧版 CronJob，需先执行 `kubectl delete cronjob net-tools -n default --ignore-not-found`，否则旧调度仍会创建任务。已有的常驻 Deployment 也不会因部署 Job 而停止；仅需临时诊断时不要同时部署它。

### 权限和诊断范围

- 默认使用独立 Pod 网络，只能抓取该 Pod 可见的流量，不能直接抓其他业务 Pod 的流量；需要复现业务 Pod 的 NetworkPolicy、Sidecar 或 DNS 配置时，应在目标 Pod 的网络命名空间内诊断。
- 默认以 root 运行，移除全部 capabilities 后仅添加 `NET_RAW`，用于原始套接字及抓包；未开启 `privileged`，不挂载 ServiceAccount Token。此配置不满足 Pod Security `baseline` / `restricted`，需要管理员授权的诊断命名空间或豁免策略。
- 默认 CPU 上限为 1 核、内存上限为 512Mi；大流量抓包前按需调整，避免容器限额影响结果。
- `/captures` 使用 512Mi 的 `emptyDir`，Pod 删除或重建后数据丢失，重要抓包需及时导出。

## License

MIT
