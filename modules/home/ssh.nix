{
  config,
  lib,
  vars,
  ...
}: {
  options.my.ssh.enableAliyunHost = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "是否写入 aliyun-01 的 SSH 主机别名（工作本关闭）。";
  };

  config = {
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings."*" = lib.mkDefault {};
      extraConfig = lib.mkIf config.my.ssh.enableAliyunHost ''
        Host aliyun-01
          HostName et.zineyu.cn
          User root
      '';
    };

    home.file.".ssh/authorized_keys".text = "${vars.ssh.personalPublicKey}\n";
  };
}
