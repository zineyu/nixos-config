# Darwin 侧的基线入口。Darwin 目前没有任何子系统，需要时按 env/<name>/darwin/
# 的约定新增，并在 hosts/<hostname>/envs.nix 里列出。
{
  imports = [../base/darwin];
}
