# NixOS 个人配置

个人 NixOS 与 nix-darwin 配置仓库：单个 flake 同时管理系统配置与 Home Manager 用户环境，桌面为 Umbriel + Noctalia。

## 快速开始

`<host>` 为 `flake.nix` 中注册的主机名（`tianxuan`、`aliyun-01`、`macbook-air-01`、`work-hp-laptop`）。

```bash
nix build .#<host>                       # 只构建，不应用
just switch <host>                       # 应用 NixOS 主机
just switch-darwin <host>                # 应用 Darwin 主机
nix fmt                                  # alejandra 格式化
nix flake check --print-build-logs       # 格式、死代码、statix 与求值检查
```

## 开发环境

`devenv shell` 进入开发环境（定义在 `devenv.nix`），提供 `alejandra`、`deadnix`、`statix`、`sops`、`ssh-to-age`、`just`、`cachix`。

## 结构

- `pkgs/`：自维护包定义（含 NixPak 包装）
- `modules/`：原子能力模块（`shared/`、`system/`、`home/`）
- `profiles/`：可组合角色与平台基线（`base/`、`home/`、`desktop-wayland/`、`server.nix`）
- `hosts/`：每台机器的唯一入口（`hosts/<host>/default.nix`）
- `docs/`：架构规范与演进文档（含 [secrets.md](docs/secrets.md)）

详细约定见 `AGENTS.md`。
