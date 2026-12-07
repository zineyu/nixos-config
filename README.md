# NixOS 个人配置

个人 NixOS 与 nix-darwin 配置仓库：单个 flake 同时管理系统配置与 Home Manager 用户环境，桌面为 Umbriel + Noctalia。

## 快速开始

`<host>` 取 `inventory.nix` 的 attr key（当前为 `tianxuan`、`aliyun-01`、`macbook-air-01`、`work-hp-laptop`）。

```bash
nixos-rebuild build --flake .#<host>     # 只构建，不应用
sudo nixos-rebuild switch --flake .#<host>  # 应用（修改系统状态）
just deploy aliyun-01                    # 远程主机经 deploy-rs 部署
nix fmt                                  # alejandra 格式化
nix flake check --print-build-logs        # 格式、死代码、结构 lint、求值、deploy 检查
```

## 开发环境

`devenv shell` 进入开发环境，定义在 `devenv.nix`。它提供 `alejandra`、`deadnix`、`statix`、`sops`、`ssh-to-age`、`just`、`deploy-rs`、`cachix`，以及带 tree-sitter 语法的 python（结构 lint 用）。装了 direnv 的话可以自建 `.envrc`（内容 `use devenv`）后 `direnv allow`，该文件不提交。

## 结构

模块的归属规则、Layout 表与改动规则见 `AGENTS.md`；Host Inventory、Unit、Env Subsystem、Knob 等术语的定义见 `GLOSSARY.md`。

## Secrets

`sops-nix` 管理，`secrets/` 只放加密文件，recipient、轮换流程与 Headscale 接入见 `docs/secrets.md`。禁止提交明文凭据，也禁止让 secret 进入 Nix store。

## 许可

本仓库为个人配置，无特定许可。如引用，风险自负。
