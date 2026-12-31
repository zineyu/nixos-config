{
  inputs,
  pkgs,
  ...
}: let
  llmAgents = inputs.llm-agents-nix.packages.${pkgs.stdenv.hostPlatform.system};
in {
  imports = [
    ../../profiles/base/wsl.nix
    ../../profiles/home/cli.nix
    ../../modules/system/docker.nix
  ];

  time.timeZone = "Asia/Shanghai";

  home-manager.users.zine = {
    home.packages = [
      llmAgents.antigravity-cli
    ];

    # 工作域独立子密钥（仅用于工作/GitHub，不授予个人主机与 aliyun-01 登录权）。
    my.gnupg = {
      signingKey = "E367A7424AEABBDD!";
      authKeygrip = "97247F24C5BF4D060E660BCDB822E74F93045E59"; # gitleaks:allow
    };
    my.ssh.enableAliyunHost = false;
  };

  system.stateVersion = "26.05";
}
