# NixOS 个人配置

个人 NixOS 系统配置仓库，使用 Flakes 管理系统与用户环境、桌面环境（niri + DankMaterialShell）及开发工具链。

## 快速开始

构建当前主机配置（`<host>` 取 `inventory.nix` 的 attr key，例如 `tianxuan`），但不应用：

```bash
nixos-rebuild build --flake .#<host>
```

应用配置（会修改系统状态，执行前请确认）：

```bash
sudo nixos-rebuild switch --flake .#<host>
```

远程主机（`aliyun-01`）可通过 `deploy-rs` 部署：

```bash
nix run .#deploy -- .#aliyun-01
# 或如果已安装 deploy-rs
just deploy aliyun-01
```

格式化：

```bash
nix fmt
```

配置检查（格式、死代码、结构 lint、求值、deploy 检查）：

```bash
nix flake check
```

## 开发环境

开发环境使用 [devenv](https://devenv.sh/)，配置在 `devenv.nix` 中。进入开发环境：

```bash
devenv shell
```

如果本机装了 direnv，可以自己在仓库根目录放一个 `.envrc`（内容 `use devenv`）后执行 `direnv allow`；仓库不提交这个文件。

开发环境包含 `alejandra`、`deadnix`、`statix`、`sops`、`ssh-to-age`、`just`、`git`、`deploy-rs` 等工具。

## 目录结构

| 路径 | 说明 |
|------|------|
| `flake.nix` | Flake 入口，基于 flake-parts `mkFlake` 声明 inputs、formatter、checks、`packages.nix-conf`、扫描 `pkgs/` 得到的自定义包、`nixosConfigurations` 和 `deploy`（开发环境 devShell 由 `devenv.nix` 提供） |
| `inventory.nix` | Host inventory：每台机器的 `system` / `platform`（nixos / wsl / darwin）/ `form`（vm / pc / server）/ `profile`（work / personal）/ `facts`（GPU、显示器，必填）/ `tags`（描述性标签）/ `userEnvironment` / `homeStateVersion` / `deploy`。**唯一的 host 差异来源**——模块全部被广播，是否生效由 `host.hasTag`、`host.platform`、`host.form`、`host.profile` 与 `host.facts` 决定（当前为 `tianxuan`、`aliyun-01`、`macbook-air-01`、`work-hp-laptop`） |
| `hosts/<hostname>/default.nix` | 该机器的系统事实：导入 `hardware-configuration.nix`，只写引导器、内核、时区、secret 接线等；不写任何软件选择，也不导入模块树（由 `lib/mkSystem.nix` 广播） |
| `hosts/<hostname>/home.nix` | Machine File（可选）：只允许 `zine.*` knob 赋值，例如字号、布局。软件归属由 `tags` 里的标签表达，硬件差异走 `facts`——文件不存在即「这台机没有程度差异」 |
| `hosts/<hostname>/hardware-configuration.nix` | `nixos-generate-config` 生成的硬件扫描结果 |
| `programs/<category>/<name>/` | 每个纯软件一个自包含目录：模块自己测试所需的前提（`gui` 标签、`host.form.pc`、`host.platform.linux`，或什么都不需要）；按 shell/terminal/dev/gui/misc 分类 |
| `pkgs/<name>/` | 自定义包配方：`package.nix`（attr 名 = 目录名，`nix build .#<name>`），自维护的 `update.sh` 与配方同居；供 `nix-update --flake <name>` 与 CI 更新。唯一例外是 pi 扩展 `pi-fff`：它构建的源码树就是自己所在的目录（`src = ./.`），因此配方留在源码旁 |
| `modules/nixos/` | NixOS 系统模块：`common/`（无条件基线，含 Docker）、`hardware/nvidia.nix`（`facts.gpu.vendors` 含 nvidia）、`platform/`（`wsl.nix` 按 `platform.wsl`、`wsl-config.nix`）、`desktop/`（桌面层的系统级部分，按 `gui` 标签）、`server/`（`form.server`） |
| `modules/darwin/` | nix-darwin 系统模块：`default.nix` 广播，`sops.nix` 恒启用 |
| `modules/home-manager/` | Home Manager 模块：`common/`（`common.nix` 兼容版本、`agent-skills/`）、`desktop/`（用户级桌面层：niri、DankMaterialShell、环境变量、fontconfig、图标主题、XDG 用户目录等，按 `gui` 标签 + `platform.linux` 生效），由 `lib/mkSystem.nix` 接入 |
| `modules/shared/` | 跨平台叶子：`sshd.nix`（`host.profile.personal`）、`tailscale/{nixos,darwin}.nix`（`host.profile.personal`）、`mihomo/{config.yaml,nixos,darwin}.nix`（`host.platform` + `host.form.pc`） |
| `skills/<command>/<name>/` | Agent skill 源目录。`<command>` 是分组名；`principles/`、`tools/` 与 `references/` 是共享桶。每个 skill 经 Home Manager 扁平安装到 `~/.agents/skills/<name>`，pi 侧用 `/skill:<name>` 调用 |
| `overlays/` | overlay 函数：`nixpaks.nix`（`pkgs.nixpaks.*`）与它的 manifest 目录 `nixpaks/`（`common.nix`、`qq.nix`、`wechat.nix`） |
| `lib/` | 可复用 Nix 函数（`mkSystem.nix`、`host-axes.nix`、`nix-settings.nix`、`scanPaths.nix`、`mkUpdateScript.nix`） |
| `vars/default.nix` | 共享身份：`git` 身份与 `ssh.zinePublicKey`。机器事实属于 `inventory.nix` 的 `facts` |
| `docs/module-reference.md` | 模块与辅助函数速查表 |
| `docs/secrets.md` | sops-nix 与 secret 管理说明 |
| `docs/research/` | 外部参考仓库的调研记录（`README.md` 是索引） |
| `secrets/` | `sops-nix` 加密的 secrets |
| `Justfile` | 常用命令快捷方式（`build`、`check`、`deploy`、`lint-skills`、`ssh-hosts` 等） |

## 安全与 Secrets

- `nixos-rebuild switch` 会修改系统配置，执行前请确认。
- 通过 `home-manager.nixosModules.home-manager` 集成的用户配置，会在 `switch` 时一并激活并修改用户主目录中的配置文件。
- Secrets 使用 `sops-nix` 管理，由 `secrets/` 和 `.sops.yaml` 配置。禁止在仓库中明文提交 API key、token、密码。
- 敏感配置应使用占位符或 secret 引用，禁止明文进入 Nix store。

## 进一步阅读

| 文件 | 内容 |
|------|------|
| `AGENTS.md` | 构建命令、代码风格、模块结构、改动规则与安全注意事项 |
| `GLOSSARY.md` | 项目上下文、术语表与示例对话（模块边界） |
| `docs/module-reference.md` | 模块与辅助函数速查表，以及结构规则 R1–R4 |
| `docs/secrets.md` | sops-nix secret 管理流程 |
| `docs/research/README.md` | 外部参考仓库的调研记录索引 |

## 许可

本仓库为个人配置，无特定许可。如引用，风险自负。
