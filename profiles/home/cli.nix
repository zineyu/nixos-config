# 个人开发机通用 CLI 用户环境（tianxuan / macbook-air-01 / work-hp-laptop 共享）。
# 有独立配置的程序作为 modules/home/* 导入；零配置的纯工具直接按主题列出。
{
  inputs,
  lib,
  pkgs,
  ...
}: let
  llmAgents = inputs.llm-agents-nix.packages.${pkgs.stdenv.hostPlatform.system};
  codegraph = pkgs.callPackage ../../pkgs/codegraph/package.nix {};
  jj-bond = pkgs.callPackage ../../pkgs/jj-bond/package.nix {};
in {
  home-manager.users.zine = {
    imports = [
      ../../modules/home/atuin.nix
      ../../modules/home/bash.nix
      ../../modules/home/fabric
      ../../modules/home/fish.nix
      ../../modules/home/git.nix
      ../../modules/home/gnupg.nix
      ../../modules/home/jj.nix
      ../../modules/home/nh.nix
      ../../modules/home/nixvim
      ../../modules/home/pi
      ../../modules/home/ssh.nix
      ../../modules/home/starship.nix
      ../../modules/home/yazi
      ../../modules/home/zellij
    ];

    home.stateVersion = lib.mkDefault "26.05";
    programs.home-manager.enable = true;

    programs.devenv = {
      enable = true;
      enableBashIntegration = true;
      enableFishIntegration = true;
      # TODO: nixpkgs 修复 nixComponents_git 的 libgit2 版本后移除此覆盖。
      # nixpkgs 给 nixComponents_git 配了 libgit2 2.0，而 devenv 2.4.0 仍用 Nix 2.35 源码，编译不过。
      package = pkgs.devenv.override {
        nixVersions =
          pkgs.nixVersions
          // {
            nixComponents_git = pkgs.nixVersions.nixComponents_git.overrideScope (
              _: _: {inherit (pkgs) libgit2;}
            );
          };
      };
    };

    programs.zoxide = {
      enable = true;
      enableFishIntegration = true;
    };

    home.packages = with pkgs; [
      # 文本搜索、浏览与结构化查询
      ast-grep
      bat
      difftastic
      duckdb
      eza
      fd
      fzf
      jless
      jq
      ripgrep
      tree
      yq-go

      # 系统监控与日常工具
      btop
      fastfetch
      kondo
      lnav
      ncdu
      nvtop
      tealdeer
      trash-cli

      # 归档与压缩
      pigz
      unzip
      zip

      # 文档与媒体处理
      aria2
      d2
      ffmpeg
      glow
      hugo
      imagemagick
      pandoc
      yt-dlp

      # 开发与运维 CLI
      age
      bitwarden-cli
      buf
      codegraph
      curl
      github-cli
      jj-bond
      just
      lazygit
      llmAgents.dsh
      sops
    ];
  };
}
