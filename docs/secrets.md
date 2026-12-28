# Secret 管理体系目标架构与演进路线

> 状态：目标规范（待分阶段落地）
> 适用范围：NixOS（`tianxuan`、`aliyun-01`、`work-hp-laptop`）、nix-darwin（`macbook-air-01`）与 Home Manager

本文档定义本仓库基于 `sops-nix` + `age` 的 Secret 管理最终目标架构、权限矩阵、模块结构、自动化门禁与分阶段迁移路线。

---

## 概述与现状基线

### 已落地的良好实践

- **统一工具链与跨平台接入**：以 `sops-nix` + `age` 为唯一 Secret 管理底座，分别在 `profiles/base/nixos.nix`、`profiles/base/darwin.nix`、`profiles/base/home-manager.nix` 统一接入，且 `sops-nix` 跟随主 `nixpkgs`。
- **声明就近内聚（Co-location）**：各服务与用户模块自行声明 `sops.secrets.*` 和 `sops.templates.*`；服务端备份（`modules/system/backup.nix`）与告警（`modules/system/notify.nix`）遵循 IoC，只依赖主机 `defaultSopsFile`。
- **现代 systemd 凭证交付**：`modules/system/mihomo-nixos.nix` 与 `modules/system/mihomo-sub/default.nix` 已采用 `DynamicUser = true` + `LoadCredential` + 沙箱隔离。
- **平台启动竞态与 CI 隔离**：`modules/shared/darwin-daemon.nix` 处理了 macOS LaunchDaemon 早于密文/网络就绪的竞态；`Justfile` 的 `push-cachix` 仅在内存中解密；GitHub Actions 凭据与仓库 sops 隔离。

### 当前核心风险

| 级别 | 问题 | 影响 |
|---|---|---|
| P0 | 单一共享主密钥 `&zine_desktop` 跨机复制（`tianxuan`、`macbook-air-01`、`work-hp-laptop` 共用） | 零主机隔离，爆炸半径 100%；工作本可解密 `aliyun-01.yaml` 等全部高敏凭据；无法单机吊销；缺少独立冷备恢复密钥 |
| P1 | GPG 私钥（含全网 SSH 登录与 `root@aliyun-01` 权限子密钥 `openpgp:0xF933CFED`）经 `profiles/home/cli.nix` 无差别下发到所有开发机 | 个人服务器 root 访问能力自动扩散到公司工作本；`maxCacheTtl` 长达 30 天 |
| P1 | 缺少防明文提交、加密完整性与收件人漂移检查；CI `watch-paths` 漏掉 `secrets/**` 与 `.sops.yaml` | 误覆盖明文或忘记运行 `just sops-updatekeys` 难以在提交/PR 阶段拦截 |
| P2 | Home Manager 的 sops 全局配置耦合在 `modules/home/gnupg.nix` | `atuin.nix`、`ssh.nix` 隐式依赖 `gnupg.nix`，无法按主机独立关闭 GPG |
| P2 | `notify.nix` 通过 URL query 传 token 且以 root 运行；`luogu-checkin.nix` 沙箱不足；存在空文件与过期路径注释 | 本机进程表泄露风险与维护噪音 |

---

## 一、设计原则

1. **最小权限与主机隔离**：每台主机、每个用户环境持有独立 `age` 密钥，只被授予其实际需要的密文文件；禁止将工作本（`work-hp-laptop`）纳入个人核心资产的解密范围。
2. **三权分立（Admin / Recovery / Per-Host）**：管理员编辑密钥、离线冷备恢复密钥与主机运行时解密密钥职责彻底分离；管理员私钥永不部署到 `/var/lib/sops-nix/key.txt` 或非信任设备。
3. **Recovery Key 离线独立冷备**：必须存在一把独立于日常设备与自建服务的恢复私钥，避免与 `aliyun-01` 上的 Vaultwarden 形成灾备循环依赖（Vaultwarden 依赖 `aliyun-01.yaml` 中的 `restic_s3` 密码恢复，因此 Recovery Key 绝不能仅保存在自建 Vaultwarden 中）。
4. **声明就近内聚，运行时优先 `LoadCredential`**：新建 NixOS 服务以 `DynamicUser = true` + `LoadCredential` 为基准，尽量避免通过 `EnvironmentFile` 或命令行参数暴露凭据。
5. **机械门禁优于人工约定**：防明文泄露、加密格式完整性、收件人一致性与密文求值检查必须由 git hook 和 CI 自动强制执行，不依赖注释提醒。

---

## 二、目标密钥体系与权限矩阵

### 1. 密钥角色定义

| 锚点名称 | 角色 | 存储位置与约束 |
|---|---|---|
| `&admin_zine` | 管理员编辑密钥 | 仅驻留个人主控机用户目录，最终演进为 **YubiKey + `age-plugin-yubikey`**（启用 `--touch-policy always`）；绝不放入任何主机系统目录或 `work-hp-laptop` |
| `&admin_recovery` | 离线冷备恢复密钥 | 离线生成的纯软件 `age` 密钥，本地不常驻磁盘；保存于**独立于 `aliyun-01` 的离线介质**（如第三方密码库 + 加密 U 盘/纸质抄录），作为全部 `secrets/*.yaml` 的兜底收件人 |
| `&host_aliyun` | `aliyun-01` 系统 Host Key | 由 `/etc/ssh/ssh_host_ed25519_key` 经 `ssh-to-age` 派生（维持现状） |
| `&host_tianxuan` | `tianxuan` 系统 Host Key | 本机独立密钥（不再复用管理员密钥） |
| `&host_macbook` | `macbook-air-01` 系统 Host Key | 本机独立 `/var/lib/sops-nix/key.txt`（不再复用管理员密钥） |
| `&user_tianxuan` | `tianxuan` 用户 HM Key | `~/.config/sops/age/keys.txt`（独立于系统 Host Key） |
| `&user_macbook` | `macbook-air-01` 用户 HM Key | `~/.config/sops/age/keys.txt`（独立于系统 Host Key） |
| `&user_work` | `work-hp-laptop` 用户 HM Key | `~/.config/sops/age/keys.txt`（仅用于该工作本明确授权的最小密文集合） |

### 2. 各主机密钥配置规范

| 主机 | 系统级 `sops.age` 配置 | 用户级（HM）`sops.age.keyFile` | 对应锚点 |
|---|---|---|---|
| `aliyun-01` | `sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"]` | 无 HM 用户环境 | `&host_aliyun` |
| `tianxuan` | 显式二选一并固定：改用 `sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"]`（与 `aliyun-01` 统一），或设为 `keyFile = "/var/lib/sops-nix/key.txt"; sshKeyPaths = [];` 并启用 `generateKey = true` 生成机器专属密钥 | `~/.config/sops/age/keys.txt` | `&host_tianxuan` / `&user_tianxuan` |
| `macbook-air-01` | `keyFile = "/var/lib/sops-nix/key.txt"; sshKeyPaths = [];`（本机独立 `age-keygen` 生成） | `~/.config/sops/age/keys.txt` | `&host_macbook` / `&user_macbook` |
| `work-hp-laptop` | 无系统级 sops | `~/.config/sops/age/keys.txt` | `&user_work` |

### 3. `secrets/*.yaml` 收件人权限矩阵

| Secret 文件 | `&admin_zine` + `&admin_recovery` | `&host_aliyun` | `&host_tianxuan` | `&host_macbook` | `&user_tianxuan` | `&user_macbook` | `&user_work` |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| `secrets/aliyun-01.yaml` | ✅ | ✅ | — | — | — | — | — |
| `secrets/luogu-checkin.yaml` | ✅ | ✅ | — | — | — | — | — |
| `secrets/easytier.yaml` | ✅ | ✅ | ✅ | ✅ | — | — | — |
| `secrets/mihomo.yaml` | ✅ | ✅ | ✅ | ✅ | — | — | — |
| `secrets/cachix.yaml` | ✅ | — | — | — | ✅ | ✅ | — |
| `secrets/ssh-hosts.yaml` | ✅ | — | — | — | ✅ | ✅ | —（默认不下发） |
| `secrets/gnupg.yaml` | ✅ | — | — | — | ✅ | ✅ | **❌ 禁止下发** |
| `secrets/atuin.yaml` | ✅ | — | — | — | ✅ | ✅ | 按需决定是否共享历史 |

> 注：若 `macbook-air-01` 短期没有独占密文，移除空的 `secrets/macbook-air-01.yaml` 及其 `.sops.yaml` 规则与 `defaultSopsFile` 声明。

### 4. 目标 `.sops.yaml` 结构示例

```yaml
keys:
  - &admin_zine age1<replace-with-admin-or-yubikey-pubkey>
  - &admin_recovery age1<replace-with-offline-recovery-pubkey>
  - &host_aliyun age1<replace-with-aliyun-ssh-to-age-pubkey>
  - &host_tianxuan age1<replace-with-tianxuan-host-pubkey>
  - &host_macbook age1<replace-with-macbook-host-pubkey>
  - &user_tianxuan age1<replace-with-tianxuan-user-pubkey>
  - &user_macbook age1<replace-with-macbook-user-pubkey>
  - &user_work age1<replace-with-work-user-pubkey>

creation_rules:
  - path_regex: ^secrets/(aliyun-01|luogu-checkin)\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
          - *host_aliyun

  - path_regex: ^secrets/(easytier|mihomo)\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
          - *host_aliyun
          - *host_tianxuan
          - *host_macbook

  - path_regex: ^secrets/(cachix|gnupg|ssh-hosts)\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
          - *user_tianxuan
          - *user_macbook

  - path_regex: ^secrets/atuin\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
          - *user_tianxuan
          - *user_macbook
          # 如需在工作本共享历史记录，再按需加入 *user_work
```

---

## 三、模块结构与运行时加固目标

### 1. Home Manager sops 底座解耦

将目前混在 `modules/home/gnupg.nix` 中的全局 sops 配置抽离到独立的 `modules/home/sops.nix`（或整合至 `profiles/base/home-manager.nix`）：

- 集中声明 `sops.age.keyFile`、`sops.defaultSopsFormat = "yaml"` 及 `home.activation.sops-nix` 的跨平台激活逻辑。
- **移除**全局 `sops.defaultSopsFile = ../../secrets/gnupg.yaml`。
- 改为在 `modules/home/gnupg.nix` 内显式声明 `sops.secrets.gnupg_private_key.sopsFile = ../../secrets/gnupg.yaml;`。
- 完成后，`modules/home/atuin.nix` 与 `modules/home/ssh.nix` 不再隐式依赖 `gnupg.nix`，`work-hp-laptop` 可安全禁用个人 `gnupg.nix` 及私服 SSH 配置。

### 2. GPG 与 SSH 身份演进

- **最终目标（硬件密钥）**：使用 YubiKey（建议两把互备）统一承载：
  - OpenPGP 子密钥（Git 提交签名、SSH 登录 `aliyun-01` 与各个人主机），私钥永不落盘，逐步移除 `secrets/gnupg.yaml`；
  - PIV + `age-plugin-yubikey` 作为 `&admin_zine`，物理触摸确认解密。
- **过渡期方案**：
  - 将 GPG 主密钥（Certify 能力）剥离至离线冷备，`secrets/gnupg.yaml` 仅导出子密钥（`gpg --export-secret-subkeys`）；
  - 缩短 `services.gpg-agent` 的 `maxCacheTtl` 与 `maxCacheTtlSsh`（例如从 30 天降至 1 天）；
  - 在 `work-hp-laptop` 上禁用个人 GPG 导入，避免下发 `root@aliyun-01` 的认证能力。

### 3. 服务端运行时加固

- **新服务统一基准**：参考 `modules/system/mihomo-nixos.nix` 与 `modules/system/mihomo-sub/default.nix`，优先采用 `DynamicUser = true` + `LoadCredential` + systemd 沙箱参数（`ProtectSystem = "strict"`、`ProtectHome = true`、`PrivateTmp = true`、`NoNewPrivileges = true`）。
- **`modules/system/notify.nix`**：
  - 不再将 `$GOTIFY_TOKEN` 拼接在 `curl` 的 URL 参数中（避免通过 `/proc/<pid>/cmdline` 或报错日志泄露），改用 `curl -K -` 经 stdin 传入 `header = "X-Gotify-Key: ..."`；
  - 通过 `LoadCredential` 读取密钥文件，服务降权为 `DynamicUser = true` + `SupplementaryGroups = ["systemd-journal"]`。
- **`modules/system/luogu-checkin.nix`**：
  - 补齐 `NoNewPrivileges = true`、`ProtectSystem = "strict"`、`PrivateTmp = true`；
  - 接入 `unitConfig.OnFailure = ["notify-gotify@%n.service"]`。

### 4. 平台一致性与杂项清理

- **`hosts/tianxuan/default.nix`**：明确 `sops.age.sshKeyPaths`，避免在同时存在 `keyFile` 时仍隐式尝试读取 `/etc/ssh/ssh_host_ed25519_key`。
- **`secrets/macbook-air-01.yaml`**：若无独占字段则删除该空文件及对应引用。
- **nix-darwin 密文轮换重载**：`sops-nix` 在 Darwin 上不会通过 `restartUnits` 自动重启 LaunchDaemon；更新 `easytier.yaml` 或 `mihomo.yaml` 并激活后，需在目标 Mac 上执行 `sudo launchctl kickstart -k system/org.nixos.<daemon>`（或在激活脚本中基于密文哈希变更触发重载）。
- **过期注释清理**：同步修正 `secrets/aliyun-01.yaml.template`（`hosts/aliyun-01/system.nix`、`env/server/system/*`）与 `modules/shared/mihomo/config.yaml`（`units/mihomo/*`）中的旧路径引用。
- **务实复核 `secrets/ssh-hosts.yaml`**：若 `vault.zineyu.cn`、`gotify.zineyu.cn`、`atuin.zineyu.cn`、`et.zineyu.cn` 已直接解析到 `aliyun-01`（非 CDN 反代），真实 IP 已公开可查；仅在存在独立管理 IP 或隐藏需求时继续保留该文件。

---

## 四、自动化安全门禁与 CI 规范

1. **本地防泄露钩子（`devenv.nix`）**
   - 在 `git-hooks.hooks` 中启用 `gitleaks`（`pkgs.gitleaks`），拦截误提交的 token、`AGE-SECRET-KEY-` 与明文私钥。
2. **Flake 静态门禁（`flake.nix` 的 `checks.lint`）**
   - 新增离线 Python 校验脚本，覆盖两项检查：
     - **加密完整性**：扫描 `secrets/*.yaml`（排除 `*.template`），确保每个文件均存在顶层 `sops:` 元数据块且所有非元数据叶节点已加密（`ENC[...]`），彻底防止被模板明文覆盖；
     - **收件人一致性**：解析 `.sops.yaml` 的 `creation_rules` 并与每个 `secrets/*.yaml` 实际的 `sops.age[].recipient` 集合比对，存在漂移时直接失败并提示运行 `just sops-updatekeys`。
3. **CI 触发路径（`.github/workflows/build.yml`）**
   - 在 `watch-paths` 中补充 `secrets/**` 与 `.sops.yaml`，确保仅修改密文或规则文件时也能触发 `eval` 任务，执行 `sops-nix` 的 `validateSopsFiles` 检查。
4. **Git 忽略兜底（`.gitignore`）**
   - 追加 `keys.txt`、`*.age-key`、`*.pem` 等私钥文件名规则作为纵深防御。

---

## 五、分阶段实施路线与验收清单

### Phase 1（P0）：密钥三权分立与无锁死切换

严格按以下顺序执行，避免切换期间锁死无法解密：

- [ ] 在个人主控机生成新 `&admin_zine`（或配置 YubiKey `age-plugin-yubikey`），离线生成 `&admin_recovery` 并备份至独立于 `aliyun-01` 的离线介质；用临时环境变量 `SOPS_AGE_KEY_FILE` 验证 `&admin_recovery` 可正常加解密测试密文。
- [ ] 在各主机分别生成独立系统 Host Key（`&host_tianxuan`、`&host_macbook`，保留 `&host_aliyun`）与独立用户 HM Key（`&user_tianxuan`、`&user_macbook`、`&user_work`）。
- [ ] 将所有新公钥写入 `.sops.yaml` 并按权限矩阵配置 `creation_rules`，运行 `just sops-updatekeys` 重新加密全部 `secrets/*.yaml`。
- [ ] 逐台主机更新 `sops.age` 配置并执行切换与重启验证，确认 `sops-nix` 服务与所有依赖密文的业务正常激活。
- [ ] 从所有非主控机及所有 `/var/lib/sops-nix/key.txt` 中清除旧共享密钥 `&zine_desktop` 副本；从 `.sops.yaml` 移除 `&zine_desktop` 并再次执行 `just sops-updatekeys`。
- [ ] 轮换曾被工作本 `&zine_desktop` 副本覆盖过的高敏凭据（优先轮换 `aliyun-01.yaml` 中的 Vaultwarden `ADMIN_TOKEN`、Restic S3 凭据、Gotify token、`easytier` `network_secret` 及 `cachix` auth token）。

### Phase 2（P1）：模块解耦、自动化门禁与清理

- [ ] 抽离 `modules/home/sops.nix`，消除 `atuin.nix` / `ssh.nix` 对 `gnupg.nix` 的隐式耦合；在 `work-hp-laptop` 上关闭个人 `gnupg.nix`。
- [ ] 在 `devenv.nix` 启用 `gitleaks` git hook。
- [ ] 在 `flake.nix` 的 `checks.lint` 增加 SOPS 加密完整性与收件人漂移校验脚本。
- [ ] 在 `.github/workflows/build.yml` 的 `watch-paths` 中加入 `secrets/**` 和 `.sops.yaml`。
- [ ] 在 `.gitignore` 增加私钥文件名兜底规则。
- [ ] 统一 `tianxuan` 的 `sshKeyPaths`、清理空的 `secrets/macbook-air-01.yaml`（如确认无需保留），并修正 `secrets/aliyun-01.yaml.template` 与 `modules/shared/mihomo/config.yaml` 中的过期路径注释。

### Phase 3（P2）：运行时加固与硬件密钥演进

- [ ] 加固 `modules/system/notify.nix`（`curl -K -` stdin Header + `LoadCredential` + `DynamicUser`）。
- [ ] 加固 `modules/system/luogu-checkin.nix`（补齐 systemd 沙箱与 `OnFailure` 告警）。
- [ ] 落地 GPG 主密钥离线化 + 仅导出子密钥（并缩短 `maxCacheTtl`），或直接迁至 YubiKey 统一身份。
- [ ] 复核 `secrets/ssh-hosts.yaml` 的隐藏需求，决定保留或精简。

---

## 日常运维约定

- **新增主机**：先在目标机生成独立 `age` Host Key（及用户 HM Key，如有）→ 写入 `.sops.yaml` 仅授予所需文件 → 执行 `just sops-updatekeys` → 提交并部署。
- **单机丢失 / 离职交还 / 吊销**：从 `.sops.yaml` 移除对应锚点 → 执行 `just sops-updatekeys` 重新加密 → 轮换该主机曾有权限读取的所有业务凭据（移除收件人只能阻止读取新版本密文，不能让已泄露的历史明文失效）。
- **离线恢复演练**：每半年（或每次更换 `&admin_recovery` / 硬件密钥后）在隔离环境使用 `&admin_recovery` 解密一次 `secrets/aliyun-01.yaml`，确认备份可用且不依赖任何在线主机。
