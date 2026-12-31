# Secret 管理体系目标架构与演进路线

> 状态：已确认的目标规范（待分阶段落地）
> 适用范围：NixOS（`tianxuan`、`aliyun-01`、`work-hp-laptop`）、nix-darwin（`macbook-air-01`）与 Home Manager

本文档定义本仓库的最终 Secret 管理架构：**配置进 Git（纯系统级 `sops-nix` + `age`），人类身份留冷备 U 盘（现有 PGP 主密钥离线化 + 分域子密钥，彻底移除 Home Manager 层 `sops-nix`）**。

---

## 概述与现状基线

### 已落地的良好实践

- **统一系统密文底座**：以 `sops-nix` + `age` 管理服务密文，分别在 `profiles/base/nixos.nix`、`profiles/base/darwin.nix` 统一接入，且 `sops-nix` 跟随主 `nixpkgs`。
- **声明就近内聚（Co-location）**：各服务模块自行声明 `sops.secrets.*` 和 `sops.templates.*`；服务端备份（`modules/system/backup.nix`）与告警（`modules/system/notify.nix`）遵循 IoC，只依赖主机 `defaultSopsFile`。
- **现代 systemd 凭证交付**：`modules/system/mihomo-nixos.nix` 与 `modules/system/mihomo-sub/default.nix` 已采用 `DynamicUser = true` + `LoadCredential` + 沙箱隔离。
- **平台启动竞态与 CI 隔离**：`modules/shared/darwin-daemon.nix` 处理了 macOS LaunchDaemon 早于密文/网络就绪的竞态；`Justfile` 的 `push-cachix` 仅在内存中解密；GitHub Actions 凭据与仓库 sops 隔离。

### 当前核心风险与痛点

| 级别 | 问题 | 影响 |
|---|---|---|
| P0 | 单一共享主密钥 `&zine_desktop` 跨机复制（`tianxuan`、`macbook-air-01`、`work-hp-laptop` 共用），且缺少离线冷备恢复密钥 | 零主机隔离，爆炸半径 100%；工作本可解密 `aliyun-01.yaml` 等全部高敏凭据；无法单机吊销 |
| P1 | 现有 PGP 私钥已进入 `secrets/gnupg.yaml`，且经 `profiles/home/cli.nix` 无差别下发到所有开发机；`openpgp:0xF933CFED` 写入 `vars/default.nix` 全局信任 | 个人服务器 `root@aliyun-01` 与个人主机登录能力自动扩散到公司工作本；PGP 私钥密文永久留存于 Git 历史；`maxCacheTtl` 长达 30 天 |
| P1 | 缺少防明文提交、加密完整性与收件人漂移检查；CI `watch-paths` 漏掉 `secrets/**` 与 `.sops.yaml`；`.gitignore` 缺少私钥文件规则 | 误覆盖明文或忘记运行 `just sops-updatekeys` 难以在提交/PR 阶段拦截 |
| P1 | `tianxuan` 本机 `/home/zine/.config/sops/age/keys.txt` 当前权限为 `0644` | 同机其他用户可直接读取该私钥 |
| P2 | Home Manager 层 `sops-nix` 只服务一次性初始化身份，却引入跨平台激活 hack 与模块耦合 | `modules/home/gnupg.nix` 耦合了 `atuin.nix`、`ssh.nix` 全局 sops 配置与 `programs.ssh.enableDefaultConfig = false`；`git.nix` / `jj.nix` 硬编码 `signingKey = "23D4E0D603C3F90E"` |
| P2 | `notify.nix` 通过 URL query 传 token 且以 root 运行；`luogu-checkin.nix` 沙箱与 `OnFailure` 缺失；`backup.nix` / `gotify.nix` 仍用 `EnvironmentFile` | 本机进程表/日志泄露风险与运行权限偏大 |
| P2 | `secrets/macbook-air-01.yaml` 为空文件；`hosts/tianxuan/default.nix` 未显式设置 `sshKeyPaths`；`modules/shared/mihomo/config.yaml` 第 100 行存在过期路径注释 | 维护噪音与隐式回退风险 |

---

## 一、核心架构与设计原则

将**机器服务密文**、**人类身份凭据**与**日常密码**彻底分层，互不形成循环依赖：

```text
冷备 U 盘（唯一的人类身份与灾备根，age -p 或 VeraCrypt 跨平台加密）
├── 现有 PGP 主私钥 [C]（保留 B6F9CB026D8DE746C15944E8DDA2A8ACF741A8CD，离线保存，绝不进 Git）
├── PGP 吊销证书 revoke.asc
├── 个人域 / 工作域 PGP 子密钥备份（新机插盘导入一次）
├── Atuin key 备份（或新机直接执行 atuin login）
├── sops 离线恢复私钥 &admin_recovery（age 格式）
└── 灾备清单（Restic S3 凭据/密码、云商/域名/GitHub 恢复码）

Nix + sops-nix + age（仅系统级服务密文与管理员 CLI；全员 ML-KEM-768 + X25519 后量子混合密钥 `age1pq1...`；彻底移除 HM 层 sops-nix）
├── &admin_zine      ──► 个人主控机日常编辑 secrets/*.yaml + just push-cachix（age1pq1...）
├── &admin_recovery  ──► 冷备 U 盘兜底（全部 secrets/*.yaml 的必备收件人，age1pq1...）
├── &aliyun          ──► /var/lib/sops-nix/key.txt（0400 root:root，age1pq1...）
├── &tianxuan        ──► /var/lib/sops-nix/key.txt（0400 root:root，age1pq1...）
└── &macbook         ──► /var/lib/sops-nix/key.txt（0400 root:root，age1pq1...）
```

### 设计原则

1. **配置进 Git，身份留 U 盘**：`sops-nix` 只托管需要随 Nix 声明式部署/轮换的系统服务密文与管理员 CLI token；长周期人类身份（PGP 私钥、Atuin key）不进入 Git 仓库与 Git 历史。
2. **零横向移动的工作本边界**：`work-hp-laptop` **不持有任何 `age` 私钥**，也**不授予登录 `aliyun-01`、`tianxuan`、`macbook-air-01` 的 SSH 权限**；仅保留独立可吊销的 `work-*` PGP 子密钥与 `atuin login` 共享命令历史。
3. **三权分立（Admin / Recovery / Per-Host）**：管理员编辑密钥（`&admin_zine`）、离线冷备恢复密钥（`&admin_recovery`）与主机运行时解密密钥（`&aliyun` / `&tianxuan` / `&macbook`）职责分离；`&admin_zine` 不放入 `/var/lib/sops-nix/key.txt`。
4. **Recovery Key 离线独立冷备**：绝不把 `&admin_recovery` 仅保存在自建于 `aliyun-01` 的 Vaultwarden 中（Vaultwarden 恢复依赖 `aliyun-01.yaml` 中的 `restic_s3` 凭据）。建议将同一份离线强口令加密包同步留存一份至备用介质或非自建第三方介质，防止单 U 盘物理损坏。
5. **运行时优先 `LoadCredential`**：新建 NixOS 服务以 `DynamicUser = true` + `LoadCredential` + systemd 沙箱为基准。
6. **机械门禁优于人工约定**：防明文泄露、加密完整性、收件人一致性与 CI 触发路径必须由 git hook 与 CI 自动强制执行。

---

## 二、PGP 身份分域设计（保留现有主密钥）

**决策**：不迁移主密钥，继续保留 `B6F9CB026D8DE746C15944E8DDA2A8ACF741A8CD` 以维持长期身份与历史提交签名连续性；将主私钥彻底离线化，并在其下按信任域拆分子密钥。

### 1. 子密钥结构

| 信任域 | 适用主机 | 子密钥 | 用途与授权边界 |
|---|---|---|---|
| **离线根** | 仅冷备 U 盘 | 主密钥 `[C]` | 仅用于签发/延期/吊销子密钥；日常主机只保留 `sec#`（无主私钥） |
| **个人域** | `tianxuan`、`macbook-air-01` | `personal-sign [S]` | 个人机 Git / JJ 提交签名 |
| **个人域** | `tianxuan`、`macbook-air-01` | `personal-auth [A]` | 导出为 `vars.ssh.personalPublicKey`，用于 `aliyun-01`（`root`）、`tianxuan`、`macbook-air-01` 互登与 GitHub |
| **个人域** | `tianxuan`、`macbook-air-01` | `personal-encrypt [E]` | （按需）个人 PGP 解密 |
| **工作域** | `work-hp-laptop` | `work-sign [S]` | 工作本 Git / JJ 提交签名（GitHub 上仍归属同一主密钥指纹） |
| **工作域** | `work-hp-laptop` | `work-auth [A]` | 独立 SSH 公钥，仅用于工作/GitHub；**严禁**写入 `aliyun-01`、`tianxuan`、`macbook-air-01` 的 `authorized_keys` |

### 2. 安全约束与残余风险

- **子密钥有效期**：所有新建子密钥设置 1–2 年有效期，到期前挂载冷备 U 盘延期。
- **轮换旧子密钥**：由于旧 `secrets/gnupg.yaml` 曾暴露给 `&zine_desktop` 覆盖的所有设备，切换时新建一对 `personal-*` 与 `work-*` 子密钥，将各主机 `authorized_keys` 从旧 `openpgp:0xF933CFED` 替换为新的 `personal-auth` 公钥，然后吊销旧子密钥。
- **仅导出子密钥**：新机初始化时从 U 盘使用 `gpg --export-secret-subkeys` 导入对应域子密钥（严禁导入主私钥）。
- **固定签名子密钥**：`git` / `jj` 配置中使用 `<subkey-id>!` 显式指定子密钥。
- **残余风险备忘**：保留现有主密钥意味着曾经进入过 `secrets/gnupg.yaml` 的旧主私钥在 Git 历史中依然存在密文记录。该风险通过“日常主机仅留 `sec#` + 轮换子密钥 + 保管好吊销证书 + 后续轮换 `&zine_desktop`”收敛；如未来需要绝对隔离的历史起点，可再迁移至新主密钥（或 YubiKey）。

### 3. 冷备 U 盘规范

- **加密格式**：采用跨平台方案——exFAT/FAT32 U 盘上存放 **`age -p` 强口令加密的归档包**（`age` 已内置于开发环境与 `profiles/home/cli.nix`），或 VeraCrypt 容器（避免 macOS/Windows 原生挂载 LUKS2 不便）。
- **防单盘损坏**：将同一份已离线加密的归档包复制一份到备用 U 盘或非自建第三方介质（密文形态不产生对 `aliyun-01` 的循环依赖）。
- **使用纪律**：仅在签发/延期/吊销子密钥或恢复演练时挂载；**绝不插到 `work-hp-laptop`**。

---

## 三、目标 `sops-nix` 密钥体系（5 锚点 / 5 文件）

彻底移除 Home Manager 层 `sops-nix` 后，不再需要 `&user_*` 与 `&work` 锚点，也不再需要合并 `/var/lib/sops-nix/key.txt` 的 `0440` 组权限。

### 1. 密钥角色定义（全员后量子 `age1pq1...`）

> 已在当前工具链实测通过：`age` v1.4.0（`age-keygen` 默认生成 `ML-KEM-768 + X25519` 混合密钥）、`sops` 3.13.3 与当前 `sops-nix` 的 `sops-install-secrets` 均原生支持 `age1pq1...` 加解密。
> **重要**：`ssh-to-age` 只能从 Ed25519 派生传统 X25519（`age1...`），只要同一密文包含任意一个传统收件人就会被“先窃取后解密”击穿短板；因此**全部 5 个锚点均使用 `age-keygen` 生成 `age1pq1...` 密钥，不再使用 `ssh-to-age`**。

| 锚点名称 | 角色 | 存储位置与约束 |
|---|---|---|
| `&admin_zine` | 管理员编辑密钥 | 仅驻留个人主控机用户目录（`~/.config/sops/age/keys.txt`，权限 `0600`，`age1pq1...`）；绝不放入 `/var/lib/sops-nix/key.txt` 或 `work-hp-laptop` |
| `&admin_recovery` | 离线冷备恢复密钥 | 离线生成的 `age1pq1...` 私钥，仅保存于冷备 U 盘（及加密异地副本），作为全部 `secrets/*.yaml` 的兜底收件人 |
| `&aliyun` | `aliyun-01` Host Key | 本机独立 `/var/lib/sops-nix/key.txt`（`0400 root:root`，`age-keygen` 生成 `age1pq1...`，`sshKeyPaths = []`） |
| `&tianxuan` | `tianxuan` Host Key | 本机独立 `/var/lib/sops-nix/key.txt`（`0400 root:root`，`age-keygen` 生成 `age1pq1...`，`sshKeyPaths = []`） |
| `&macbook` | `macbook-air-01` Host Key | 本机独立 `/var/lib/sops-nix/key.txt`（`0400 root:root`，`age-keygen` 生成 `age1pq1...`，`sshKeyPaths = []`） |

### 2. `secrets/*.yaml` 收件人权限矩阵

| Secret 文件 | `&admin_zine` + `&admin_recovery` | `&aliyun` | `&tianxuan` | `&macbook` | 备注 |
|---|:---:|:---:|:---:|:---:|---|
| `secrets/aliyun-01.yaml` | ✅ | ✅ | — | — | Vaultwarden / Gotify / Gotify notify / Restic S3 |
| `secrets/luogu-checkin.yaml` | ✅ | ✅ | — | — | `aliyun-01` 定时任务凭据 |
| `secrets/easytier.yaml` | ✅ | ✅ | ✅ | ✅ | 系统级组网配置 |
| `secrets/mihomo.yaml` | ✅ | ✅ | ✅ | ✅ | 代理节点与 `mihomo-sub` 托管源 |
| `secrets/cachix.yaml` | ✅ | — | — | — | 仅交互执行 `just push-cachix` 时由 `&admin_zine` 解密 |

**待移除的密文文件（随 Phase 2 / Phase 1 清理）：**
- `secrets/gnupg.yaml`（移至冷备 U 盘按域手动导入）
- `secrets/atuin.yaml`（新机一次性 `atuin login` 或从 U 盘恢复 `~/.local/share/atuin/key`）
- `secrets/macbook-air-01.yaml`（空文件，无独占字段）
- `secrets/ssh-hosts.yaml`（若 `aliyun-01` 相关域名已直连解析到真实 IP，则直接移除并在 `modules/home/ssh.nix` 写明文或走 `aliyun-01-et`）

### 3. 目标 `.sops.yaml`

```yaml
keys:
  - &admin_zine age1pq1<replace-with-admin-pq-pubkey>
  - &admin_recovery age1pq1<replace-with-offline-recovery-pq-pubkey>
  - &aliyun age1pq1<replace-with-aliyun-host-pq-pubkey>
  - &tianxuan age1pq1<replace-with-tianxuan-host-pq-pubkey>
  - &macbook age1pq1<replace-with-macbook-host-pq-pubkey>

creation_rules:
  - path_regex: ^secrets/(aliyun-01|luogu-checkin)\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
          - *aliyun

  - path_regex: ^secrets/(easytier|mihomo)\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
          - *aliyun
          - *tianxuan
          - *macbook

  - path_regex: ^secrets/cachix\.yaml$
    key_groups:
      - age:
          - *admin_zine
          - *admin_recovery
```

---

## 四、模块改造与运行时加固清单

### 1. 移除 Home Manager 层 `sops-nix` 与解耦用户模块

- **`profiles/base/home-manager.nix`**：移除 `inputs.sops-nix.homeManagerModules.sops`。
- **`modules/home/gnupg.nix`**：
  - 删除 `sops` 配置块、`home.activation.sops-nix`、`importGnuPGPrivateKey` 与 `systemd.user.services.import-gnupg-private-key`；
  - 将 `programs.ssh.enableDefaultConfig = false; settings."*" = lib.mkDefault {};` 迁移至 `modules/home/ssh.nix`；
  - 暴露 `my.gnupg` 选项（`primaryFingerprint`、`signingKey`、`authKeygrip`），方便个人机与 `work-hp-laptop` 各自声明对应域的子密钥；
  - 缩短 `services.gpg-agent` 的 `maxCacheTtl` 与 `maxCacheTtlSsh`（从 30 天降至 1 天）。
- **`modules/home/git.nix` 与 `modules/home/jj.nix`**：读取 `config.my.gnupg.signingKey`（带 `!` 固定子密钥），移除硬编码的 `"23D4E0D603C3F90E"`。
- **`modules/home/atuin.nix`**：移除 `sops.secrets.atuin_key` 与 `mkOutOfStoreSymlink`；新机执行一次 `atuin login`（或从 U 盘恢复 `~/.local/share/atuin/key`）。`work-hp-laptop` 继续共享 Atuin 历史记录（保持默认 `secrets_filter` 开启，避免在命令行明文传递凭据）。
- **`modules/home/ssh.nix`**：接管 `programs.ssh.enableDefaultConfig = false`；移除 `sops.secrets.aliyun-01` / `sops.templates.ssh-hosts`，直接配置 `Host aliyun-01`（或优先走 EasyTier `aliyun-01-et`）；`authorized_keys` 仅写入 `vars.ssh.personalPublicKey`。
- **`vars/default.nix`**：更新 `ssh.zinePublicKey`（或重命名为 `ssh.personalPublicKey`）为新的 `personal-auth` 公钥；**不把 `work-auth` 写入任何服务器/个人机授权变量**。

### 2. 主机层一致性清理

- **`hosts/aliyun-01/default.nix`、`hosts/tianxuan/default.nix`、`hosts/macbook-air-01/default.nix`**：全部统一为本机独立 `keyFile = "/var/lib/sops-nix/key.txt"; sshKeyPaths = [];`（使用 `age-keygen` 生成 `age1pq1...` 后量子混合密钥，`0400 root:root`），不再使用 `ssh-to-age`。
- **`hosts/macbook-air-01/default.nix`**：已移除空的 `defaultSopsFile = ../../secrets/macbook-air-01.yaml;` 及旧注释。
- **nix-darwin 密文轮换重载**：`sops-nix` 在 Darwin 上不会通过 `restartUnits` 自动重启 LaunchDaemon；更新 `easytier.yaml` 或 `mihomo.yaml` 并激活后，需在 Mac 上执行 `sudo launchctl kickstart -k system/org.nixos.<daemon>`（或在激活脚本中按密文哈希变更触发重载）。
- **`modules/shared/mihomo/config.yaml`**：修正第 100 行过期注释 `units/mihomo/{system,darwin}.nix`。

### 3. 服务端运行时加固

- **`modules/system/notify.nix`**：
  - 将 `EnvironmentFile` 替换为 `LoadCredential`，在脚本内安全解析 `GOTIFY_TOKEN` / `GOTIFY_URL`（避免直接 `source`）；
  - 不再将 token 拼在 URL query 中，改用 `curl -K -` 经 stdin 传入 `header = "X-Gotify-Key: ..."`；
  - 降权为 `DynamicUser = true` + `SupplementaryGroups = ["systemd-journal"]`。
- **`modules/system/luogu-checkin.nix`**：补齐 `NoNewPrivileges = true`、`ProtectSystem = "strict"`、`PrivateTmp = true`，并接入 `unitConfig.OnFailure = ["notify-gotify@%n.service"]`。
- **`modules/system/backup.nix` 与 `modules/system/gotify.nix`**：后续可按需看齐 `LoadCredential`（如 Restic 改用 `RESTIC_PASSWORD_FILE`）与最小权限运行。

---

## 五、自动化安全门禁与 CI 规范

1. **本地防泄露钩子（`devenv.nix`）**
   - 在 `git-hooks.hooks` 启用 `gitleaks`（`pkgs.gitleaks`），拦截误提交的 token、`AGE-SECRET-KEY-` 与明文私钥。
2. **Flake 静态门禁（`flake.nix` 的 `checks.lint`）**
   - 使用 `pkgs.python3.withPackages (ps: [ps.pyyaml])` 新增离线校验脚本，强制检查：
     - **加密完整性**：`secrets/*.yaml`（排除 `*.template`）均含顶层 `sops:` 元数据块且所有非元数据叶节点已加密（`ENC[...]`）；
     - **收件人一致性**：解析 `.sops.yaml` 的 `creation_rules`，比对每个 `secrets/*.yaml` 实际的 `sops.age[].recipient` 集合，存在漂移即失败并提示运行 `just sops-updatekeys`。
3. **CI 触发路径（`.github/workflows/build.yml`）**
   - 在 `watch-paths` 中补充 `secrets/**` 与 `.sops.yaml`，确保仅修改密文或规则文件时也会触发检查与求值。
4. **Git 忽略兜底（`.gitignore`）**
   - 追加 `keys.txt`、`*.age-key`、`*.pem` 等私钥文件名规则作为纵深防御。

---

## 六、分阶段实施路线与验收清单

### Phase 0（立刻执行）

- [x] 在 `tianxuan` 收紧私钥权限：`chmod 700 ~/.config/sops ~/.config/sops/age && chmod 600 ~/.config/sops/age/keys.txt`。

### Phase 1（零风险仓库门禁与清理）

- [x] 在 `devenv.nix` 启用 `gitleaks` 与 `lint-sops` git hooks。
- [x] 在 `flake.nix` 的 `checks.lint` 增加基于 `pyyaml` 的 SOPS 加密完整性、后量子 `age1pq1` 前缀与收件人一致性校验（`scripts/lint-sops.py`）。
- [x] 在 `.github/workflows/build.yml` 的 `watch-paths` 加入 `secrets/**` 和 `.sops.yaml`。
- [x] 在 `.gitignore` 追加私钥文件名兜底规则。
- [x] 删除空的 `secrets/macbook-air-01.yaml` 及 `hosts/macbook-air-01/default.nix` / `.sops.yaml` 对应引用。
- [x] 修正 `modules/shared/mihomo/config.yaml` 第 100 行过期路径注释。

### Phase 2（冷备 U 盘、PGP 分域与移除 HM `sops-nix`）

- [x] 准备冷备 U 盘（`age -p` 加密包），备份现有 PGP 主私钥 `[C]` 与吊销证书 `gpg-revoke.asc`（建议同步保存一份异地加密副本）。
- [x] 在主密钥下新建 `personal-{sign,auth,encrypt}`（`2y`）与 `work-{sign,auth}`（`1y`）子密钥，并将全部子密钥备份至冷备 U 盘。
- [ ] 在全部开发机完成对应域子密钥导入（`tianxuan` 已导入 `personal-*`；待 `macbook-air-01` 导入 `personal-*`、`work-hp-laptop` 仅导入 `work-*`，确认 `gpg -K` 主钥均为 `sec#`）。
- [ ] 确认全部开发机 Atuin 已就绪（`tianxuan` 已恢复；待 `macbook-air-01` 与 `work-hp-laptop` 恢复 `~/.local/share/atuin/key` 或执行 `atuin login`）。
- [x] 改造 `profiles/base/home-manager.nix`、`modules/home/{gnupg,git,jj,atuin,ssh}.nix`、`hosts/work-hp-laptop/default.nix` 与 `vars/default.nix`：彻底移除 HM 层 `sops-nix`、`gnupg.yaml`、`atuin.yaml` 及 `ssh-hosts.yaml`，将 `authorized_keys` 切换为新的 `personal-auth` 公钥。
- [ ] 在 GitHub 挂载新公钥并在各机验证 `git` / `jj` 签名正常、`work-hp-laptop` 无法 SSH 登录任何个人设备或 `aliyun-01`；完成后吊销旧 `2026-11-04` 子密钥。

### Phase 3（`sops` 5 锚点切换与高敏凭据轮换）

- [x] 生成新的 `&admin_zine`（`age1pq1...`）与 `&admin_recovery`（存入冷备 U 盘，`age1pq1...`），并验证两把密钥均可解密全部密文。
- [x] 在 `aliyun-01`、`tianxuan`、`macbook-air-01` 各自用 `age-keygen` 生成本机独立后量子密钥（`age1pq1...`）。
- [x] 更新 `.sops.yaml` 为 5 个 `age1pq1...` 锚点 / 5 文件，运行 `sops updatekeys` 完成重加密并验证旧 `&zine_desktop` 已被拒绝。
- [x] 更新 `hosts/aliyun-01/default.nix` 与 `hosts/tianxuan/default.nix` 为 `keyFile = "/var/lib/sops-nix/key.txt"; sshKeyPaths = [];`。
- [ ] 在各主机完成原子替换与激活切换，并从所有设备清除旧 `&zine_desktop` 副本（含删除 `macbook-air-01` 与 `work-hp-laptop` 上的 `~/.config/sops/age/keys.txt`）。
- [ ] 轮换曾被旧 `&zine_desktop` 覆盖的高敏凭据（优先：`aliyun-01.yaml` 中的 Vaultwarden `ADMIN_TOKEN`、Restic S3 凭据、Gotify token、`easytier` `network_secret`、`cachix` auth token），更新冷备 U 盘灾备清单。

### Phase 4（运行时加固与可选演进）

- [x] 加固 `modules/system/notify.nix`（`LoadCredential` 安全解析 + `curl -K -` stdin Header + `DynamicUser`）。
- [x] 加固 `modules/system/luogu-checkin.nix`（systemd 沙箱 + `OnFailure`）。
- [ ] 评估跟进 `modules/system/backup.nix` / `gotify.nix` 的 `LoadCredential` / `RESTIC_PASSWORD_FILE` 加固。
- [ ] （可选）未来引入两把 YubiKey，将 `personal-*` 子密钥与 `&admin_zine` 迁至硬件钥匙，仓库结构无需重做。

---

## 日常运维约定

- **新装个人机**：用 `age-keygen` 生成后量子 `age1pq1...` 系统 Host Key（`/var/lib/sops-nix/key.txt`，`0400 root:root`）→ 加入 `.sops.yaml` 所需规则 → `just sops-updatekeys` → 部署系统 → 插冷备 U 盘执行 `gpg --import`（个人子密钥）+ `atuin login`。
- **新装/重置 `work-hp-laptop`**：无需接触 `.sops.yaml` 和任何 `age` 私钥；部署 Nix 配置 → 插冷备 U 盘仅导入 `work-*` 子密钥 → `atuin login`。
- **工作本丢失 / 离职交还**：挂载冷备 U 盘吊销 `work-sign` / `work-auth` → 从 GitHub 移除工作公钥。个人主机、`aliyun-01` 与全部 `sops` 密文无需变动。
- **个人机丢失**：从 `.sops.yaml` 移除对应主机锚点 → `just sops-updatekeys` → 吊销受影响子密钥并移除对应授权 → 轮换该主机曾有权限读取的系统凭据。
- **离线恢复演练**：每半年（或每次更换 `&admin_recovery` / 延期子密钥时）验证冷备 U 盘加密包可解开，并能用 `&admin_recovery` 解密 `secrets/aliyun-01.yaml`。
