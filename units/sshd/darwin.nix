# 同一份 sshd 配置在两个平台上都成立（两侧都声明 services.openssh）。
# lib/mkSystem.nix 按 darwin.nix 收集 Darwin 侧的 unit，因此这里转一手。
import ./system.nix
