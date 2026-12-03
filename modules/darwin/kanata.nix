# 键盘重映射（Darwin）：与 NixOS 侧共用 modules/shared/kanata/layers.kbd 的图层定义。
#
# macOS 上 kanata 不能直接用 IOHIDEventTap 抓键盘，它通过
# Karabiner-DriverKit-VirtualHIDDevice 驱动取得按键，且进程必须以 root 运行
# （驱动的 IPC 只对 root 开放）。因此这里做四件事：
#   1. 装 kanata 本体；
#   2. 用 pkgs.kanata.passthru.darwinDriver 提供驱动，并把里面的 Manager 应用复制到
#      /Applications —— 系统扩展不能从 Nix store 里激活；
#   3. 常驻两个 LaunchDaemon：驱动 IPC 服务与 kanata 本体；
#   4. 用 user agent 触发一次扩展激活。
#
# 首次部署仍需手动完成两件事，无法脚本化：
#   - 系统设置 → 通用 → 登录项与扩展 → 驱动扩展，打开
#     org.pqrs.Karabiner-DriverKit-VirtualHIDDevice，可能需要重启；
#   - 系统设置 → 隐私与安全性 → 输入监视 与 辅助功能，加入
#     ${pkgs.kanata}/bin/kanata。
# 两者缺任一，kanata 会以 `connect_failed` 或 filesystem_error 退出。
{pkgs, ...}: let
  driver = pkgs.kanata.passthru.darwinDriver;

  # 系统扩展必须在真实路径上激活，不能是 store 里的软链；与 nix-darwin 的
  # services.karabiner-elements 采用同一做法。
  managerAppDir = "/Applications/.Nix-Karabiner";
  managerApp = "${managerAppDir}/.Karabiner-VirtualHIDDevice-Manager.app";
  managerBin = "${managerApp}/Contents/MacOS/Karabiner-VirtualHIDDevice-Manager";

  vhidDaemon = "${driver}/Library/Application Support/org.pqrs/Karabiner-DriverKit-VirtualHIDDevice/Applications/Karabiner-VirtualHIDDevice-Daemon.app/Contents/MacOS/Karabiner-VirtualHIDDevice-Daemon";

  config = pkgs.writeText "kanata.kbd" ''
    (defcfg
      process-unmapped-keys yes)

    ${builtins.readFile ../shared/kanata/layers.kbd}
  '';
in {
  environment.systemPackages = [pkgs.kanata];

  system.activationScripts.postActivation.text = ''
    rm -rf ${managerAppDir}
    mkdir -p ${managerAppDir}
    cp -R ${driver}/Applications/.Karabiner-VirtualHIDDevice-Manager.app ${managerAppDir}
  '';

  launchd.daemons = {
    "org.pqrs.Karabiner-VirtualHIDDevice-Daemon" = {
      command = vhidDaemon;
      serviceConfig = {
        Label = "org.pqrs.Karabiner-VirtualHIDDevice-Daemon";
        RunAtLoad = true;
        KeepAlive = true;
      };
    };

    "dev.kanata.kanata" = {
      command = "${pkgs.kanata}/bin/kanata --cfg ${config}";
      serviceConfig = {
        Label = "dev.kanata.kanata";
        RunAtLoad = true;
        KeepAlive = true;
        StandardErrorPath = "/var/log/kanata.log";
        StandardOutPath = "/var/log/kanata.log";
      };
    };
  };

  launchd.user.agents.activate_karabiner_system_ext = {
    serviceConfig = {
      ProgramArguments = [managerBin "forceActivate"];
      RunAtLoad = true;
    };
    managedBy = "modules/darwin/kanata.nix";
  };
}
