# Secret 管理

本仓库使用 [sops-nix](https://github.com/Mic92/sops-nix) 管理敏感数据，参考了 [Mic92/dotfiles](https://github.com/Mic92/dotfiles) 的实践。

## 设计原则

- **仓库里只放加密后的 secret**：密钥、token、密码等敏感信息全部通过 `sops` 加密后提交。
- **机器优先用 SSH host key 解密**：服务器的 sops-nix 在激活时把 SSH host 私钥转换为 age 私钥，不需要单独保存服务器 age 私钥。
- **不暴露真实 IP/域名**：部署配置里只写非敏感别名（如 `aliyun-01`），真实地址写在 `secrets/ssh-hosts.yaml`。
- **非敏感事实可直接放进 host 配置**：如 SSH 公钥、固定地址和简单 state 配置可以公开。

## 当前状态

`.sops.yaml` 里有两个 age recipient：`zine_desktop`（管理员，桌面持有）与 `aliyun-01`（由服务器 SSH host key 派生）。各文件的 recipient 与内容：

| 文件 | recipient | 内容 |
|---|---|---|
| `secrets/gnupg.yaml` | `zine_desktop` | GnuPG 私钥，由 `modules/home/gnupg.nix` 导入 |
| `secrets/atuin.yaml` | `zine_desktop` | `atuin_key`（历史同步密钥），由 `modules/home/atuin.nix` 软链到 `~/.local/share/atuin/key`；`tianxuan`、`macbook-air-01` 与 `work-hp-laptop` 共用同一把，历史互通 |
| `secrets/aliyun-01.yaml` | `zine_desktop`、`aliyun-01` | `luogo_checkin` 环境变量、Vaultwarden `ADMIN_TOKEN`、Gotify 初始管理员密码、`gotify_notify` 告警 token、`restic_s3` 异地备份凭据 |
| `secrets/ssh-hosts.yaml` | `zine_desktop` | `aliyun-01` 的真实 SSH 地址，由 `modules/home/ssh.nix` 渲染成 SSH alias |
| `secrets/easytier.yaml` | `zine_desktop`、`aliyun-01` | EasyTier 网络凭据（`network_name`、`network_secret`）与引导节点地址（`bootstrap_host`），repo 管理的 host 共用 |
| `secrets/mihomo.yaml` | `zine_desktop`、`aliyun-01` | mihomo 代理凭据（sops yaml 格式的单个 `data` 键，解密内容为 `proxies:` 文档），`tianxuan` 与 `macbook-air-01` 本机使用，`aliyun-01` 用于 EasyTier 内网订阅托管 |
| `secrets/cachix.yaml` | `zine_desktop` | `auth_token`，`just push-cachix` 推送系统 closure 时使用 |
| `secrets/macbook-air-01.yaml` | `zine_desktop` | 空占位 |

`aliyun-01` 使用 `/etc/ssh/ssh_host_ed25519_key` 解密系统 secret。

`secrets/mihomo.yaml` 解密为 `/run/secrets/mihomo_proxies`，被当作 proxy-provider 文件消费。仓库里共用的 `modules/shared/mihomo/config.yaml` 只保留非敏感部分（DNS、`fake-ip-filter`、规则），`@proxies_file@` 由平台模块替换：macOS 直接指向 sops 路径并靠 `SAFE_PATHS` 授权；NixOS 把配置与凭据一并经 `LoadCredential` 挂到 `/run/credentials/mihomo.service`；`aliyun-01` 上的 `modules/system/mihomo-sub` 也以 `LoadCredential` 消费同一份密文，在 EasyTier 内网（默认 `http://aliyun-01.et.net:18080/sub`、`/sub/mobile`、`/proxies.yaml`）提供合并后的订阅。更新代理：`sops secrets/mihomo.yaml`，再按主机执行 `just switch-darwin macbook-air-01`、`just switch tianxuan` 或 `just deploy aliyun-01`。

`tianxuan` 与 `macbook-air-01` 的系统级 sops-nix 使用 `/var/lib/sops-nix/key.txt`。这是管理员 age identity 的 rootfs 副本，recipient 仍是 `zine_desktop`；系统激活早于用户 home 可用，因此不能依赖用户 home 中的 key。`/home/zine/.config/sops/age/keys.txt`（Mac 上为 `/Users/zine/.config/sops/age/keys.txt`）继续用于管理员操作和 Home Manager secret。

`work-hp-laptop`（WSL）不使用系统级 sops secret，但 Home Manager 侧的 `gnupg`、`atuin` 与 `ssh` 依赖用户级 age identity：首次部署前需将管理员 age 私钥放到 `/home/zine/.config/sops/age/keys.txt`（权限 `0600`）。

## GitHub Actions secrets

CI 使用的 secret 不经过 sops，直接在 GitHub 仓库 Settings → Secrets and variables → Actions 中配置：

- `CACHIX_AUTH_TOKEN`：cachix 推送凭证（与 `secrets/cachix.yaml` 中的 `auth_token` 相同），`.github/workflows/build.yml` 用它将每日构建的 host closure 推送到 `zineyu` cache。
- `GOTIFY_TOKEN`：Gotify 应用 token（在 `gotify.zineyu.cn` 上创建的 app token），`.github/workflows/update.yml` 与 `update-pkgs.yml` 用它推送通知。

## aliyun-01 告警与异地备份凭据

`modules/system/notify.nix`（`notify-gotify@%n.service`）与 `modules/system/backup.nix`（`restic-s3-backup.service`）通过 `sops-nix` 直接从 `secrets/aliyun-01.yaml` 读取 `gotify_notify` 与 `restic_s3` 字段并以 `EnvironmentFile` 注入。

运行 `just sops-edit aliyun-01` 按 `secrets/aliyun-01.yaml.template` 填入两个字段（多行 `KEY=VALUE` 文本）后再推送部署即可。

## tianxuan 系统 age key 初始化

首次迁移或重建 rootfs 后，把现有管理员 age identity 复制到系统路径。两个路径保存同一把私钥，因此不需要修改 `.sops.yaml` recipient 或重新加密 secret：

```bash
sudo install -d -m 0700 /var/lib/sops-nix
sudo install -m 0600 \
  /home/zine/.config/sops/age/keys.txt \
  /var/lib/sops-nix/key.txt
```

## SSH alias 与 IP 加密

仓库中的部署配置只使用非敏感别名：

```nix
nodes.aliyun-01 = {
  hostname = "aliyun-01";
  # ...
};
```

真实地址保存在 `secrets/ssh-hosts.yaml`，由 `modules/home/ssh.nix` 解密后生成 SSH alias 配置：

```ssh
Host aliyun-01
  HostName <真实 IP 或域名>
  User root
```

修改真实地址：

```bash
just ssh-hosts
# 或
sops secrets/ssh-hosts.yaml
```

## 虚拟网络（EasyTier）

Overlay 网络采用去中心化的 **EasyTier**（`dhcp = true` 自动分配 `10.126.126.0/24` + MagicDNS `*.et.net`，节点间全互信不隔离），无中心控制面状态，无需备份数据库。

网络凭据保存在共享 sops 文件 `secrets/easytier.yaml`（recipient 为 `zine_desktop` + `aliyun-01` host key，三台机器均可解密），由 `sops.templates."easytier.toml"` 在运行时渲染：

- `network_name`：EasyTier 网络名
- `network_secret`：EasyTier 网络密钥（建议随机强密码）
- `bootstrap_host`：引导/兜底中继节点 `aliyun-01` 的公网域名（如 `et.zineyu.cn`）或公网 IP

初始化或轮换凭据：

```bash
sops secrets/easytier.yaml
```

手机等移动设备在 EasyTier App 中填入相同的 `network_name`、`network_secret`，开启 DHCP 与 MagicDNS，peer 填写 `tcp://<bootstrap_host>:11010` 与 `udp://<bootstrap_host>:11010` 即可接入，直接用 `<hostname>.et.net` 互访。

新增 repo 管理的 host 若要入网：在其 `hosts/<hostname>/default.nix` 导入 `modules/system/easytier-nixos.nix`（或 `easytier-darwin.nix`），把其 age recipient 加入 `.sops.yaml` 中 `secrets/easytier.yaml` 的规则并 `sops updatekeys secrets/easytier.yaml`。

## 新增一台 host

1. 在 `flake.nix` 的 `hostDefs` 注册 host 并创建 `hosts/<hostname>/default.nix`。
2. 获取目标机器的 age recipient。服务器通常使用 SSH host key：

   ```bash
   ssh-to-age -i /etc/ssh/ssh_host_ed25519_key.pub
   # 或从本机通过 SSH 获取
   just age-key <hostname>
   ```

3. 在 `.sops.yaml` 添加 `secrets/<hostname>.yaml` creation rule，至少包含管理员 recipient，并为目标机器加入能够在激活时解密的 recipient。
4. 创建并加密 `secrets/<hostname>.yaml`（无 secret 时可跳过）。不要提交明文文件。
5. 在 host 配置中声明正确的系统级 sops-nix age key 来源（例如 `age.sshKeyPaths` 或受控的 `age.keyFile`）。
6. 构建并部署新 host：

   ```bash
   just build <hostname>
   ```

7. 部署后用 `easytier-cli peer`、`easytier-cli route` 与 `ping tianxuan.et.net` 验证虚拟网连通性。

## 修改或轮换 SOPS recipient

编辑单个加密文件：

```bash
just sops-edit aliyun-01
# 或
sops secrets/aliyun-01.yaml
```

新增 host 或轮换 age key 后，更新 recipient。下面的 glob 会把所有 YAML secret 都传给 SOPS，因此每个展开的文件都必须有匹配的 `.sops.yaml` creation rule；否则请显式列出要更新的文件：

```bash
just sops-updatekeys
# 或
sops updatekeys secrets/*.yaml
```

更新前确认每个 secret 的 creation rule 与预期 recipient 一致，防止目标机器在下一次激活时失去解密能力。

## 外部网络前置条件

EasyTier 引导/中继节点运行在 `aliyun-01` 上（默认端口 `11010`）。仓库构建只能验证配置，不能证明公网连通：

- 若 `bootstrap_host` 使用域名（如 `et.zineyu.cn`），其 A/AAAA 记录必须指向 `aliyun-01` 的可达公网地址。
- 云厂商安全组或网络 ACL 必须允许入站 `11010/TCP` 与 `11010/UDP`。
- 本机启用 Mihomo fake-IP 时，`getent`/`dig` 可能返回保留地址，不能据此判断真实公网 DNS 是否正确。

## 参考

- [sops-nix 文档](https://github.com/Mic92/sops-nix)
- [EasyTier 文档](https://easytier.cn/)
